import time, shutil, traceback
from gradio_client import Client, handle_file
t0=time.time()
log=open('/tmp/gen3d.log','w')
def L(m):
    log.write("[%6.1fs] %s\n"%(time.time()-t0,m)); log.flush()
try:
    c=Client("tencent/Hunyuan3D-2", verbose=False)
    L("connected")
    job=c.submit(None, handle_file('/tmp/aarav-apose.png'), None, None, None, None,
                 30, 5.0, 1234, 256, True, 8000, True, api_name="/generation_all")
    L("submitted")
    res=job.result(timeout=900)
    L("result: %r"%(str(res)[:400],))
    try:
        shutil.copy(res[0], '/tmp/aarav-shape.glb')
    except Exception as e:
        L("copy shape failed: %r"%(e,))
    try:
        if isinstance(res[1], str):
            shutil.copy(res[1], '/tmp/aarav-tex.glb')
        else:
            L("tex result not a path: %r"%(res[1],))
    except Exception as e:
        L("copy tex failed: %r"%(e,))
    L("DONE")
except Exception as e:
    L("FAILED: %s"%(str(e)[:500],))
    L(traceback.format_exc()[:800])
