import json, time, pathlib, urllib.request
for trial in range(3):
    for port, model in [(14000,'qwen'),(11434,'qwen3.5:4b')]:
        data=dict(model=model,messages=[dict(role='user',content='Reply with only LOCAL_OK. /no_think')],max_tokens=64,temperature=0,stream=True)
        request=urllib.request.Request(f'http://127.0.0.1:{port}/v1/chat/completions',json.dumps(data).encode(),{'Content-Type':'application/json'})
        if port==14000:
            request.add_header('Authorization','Bearer '+(pathlib.Path.home()/'.config/litellm/master.key').read_text().strip())
        start=time.monotonic()
        first=None
        reply=''
        try:
            with urllib.request.build_opener(urllib.request.ProxyHandler({})).open(request,timeout=25) as stream:
                for line in stream:
                    if not line.startswith(b'data: '): continue
                    if line.strip()==b'data: [DONE]': break
                    for choice in json.loads(line[6:])['choices']:
                        token=choice['delta'].get('content')
                        if token:
                            first=first or round(time.monotonic()-start,3)
                            reply+=token
            print(trial,model,first,round(time.monotonic()-start,3),'LOCAL_OK' in reply,flush=True)
        except Exception as error: print(model,type(error).__name__,flush=True)
