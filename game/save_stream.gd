extends RefCounted
## Disk sync is not part of a frame. One worker writes atomically; the newest pending snapshot wins.
var pending:Dictionary={}
var job:int=-1

func offer(path:String,serialized:String) -> void:
	pending[ProjectSettings.globalize_path(path)]=serialized
	poll()

func poll() -> void:
	if job>=0:
		if not WorkerThreadPool.is_task_completed(job):return
		WorkerThreadPool.wait_for_task_completion(job)
		job=-1
	if not pending.is_empty():
		var batch:=pending
		pending={}
		job=WorkerThreadPool.add_task(_write.bind(batch),false,"Store checkpoint")

func _write(batch:Dictionary) -> void:
	for path in batch:
		var temporary:String=path+".tmp"
		var f:=FileAccess.open(temporary,FileAccess.WRITE)
		if f==null:
			push_warning("Checkpoint could not be opened for writing")
			continue
		f.store_string(batch[path])
		f.flush()
		var status:=f.get_error()
		f.close()
		if status not in [OK,ERR_FILE_EOF] or DirAccess.rename_absolute(temporary,path)!=OK:
			push_warning("Checkpoint write did not replace previous data")

func flush() -> void:
	while job>=0 or not pending.is_empty():
		if job>=0:
			WorkerThreadPool.wait_for_task_completion(job)
			job=-1
		poll()
