import base64,json,os,random,re,shutil,statistics,subprocess,sys,tempfile,time,urllib.request
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
S=os.getcwd(); random.seed(5)
SRC={"claude":"final/claude","astra":"final/astra","tripo_well":"refs/well_l2","tripo_drum":"refs/drum_l2"}
CX=r"C:\Users\lemp\.vscode\extensions\openai.chatgpt-0.0.0-local\bin\windows-x86_64\codex.exe"
KEY=open(r"C:\Projekte\dungeon-defender\tools\gemini-api-key.txt").read().strip()
J=tempfile.mkdtemp(prefix="pics_")                      # neutral names, no hint who made what
def pics(k):
    d=os.path.join(J,"%06x"%random.randrange(16**6)); os.makedirs(d); o=[]
    for i,n in enumerate(("hero","sheet","phone")):
        p=os.path.join(d,f"{i+1}.jpg"); Image.open(f"{SRC[k]}/{n}.png").convert("RGB").save(p,quality=93); o.append(p)
    return o
def codex(model,prompt,im):
    out=os.path.join(J,"o%09d.txt"%random.randrange(10**9)); a=[CX,"exec","-m",model,"-c","model_reasoning_effort=medium","--skip-git-repo-check","--sandbox","read-only","--ephemeral","-C",J,"-o",out]
    for p in im: a+=["-i",p]
    r=subprocess.run(a+["-"],input=prompt,capture_output=True,text=True,encoding="utf-8",errors="ignore",timeout=900)
    if not os.path.exists(out): raise RuntimeError((r.stderr or "")[-300:])
    return open(out,encoding="utf-8").read()
GM=[None]
def gemini(_,prompt,im):
    parts=[{"text":prompt}]+[{"inline_data":{"mime_type":"image/png" if p.endswith("png") else "image/jpeg","data":base64.b64encode(open(p,"rb").read()).decode()}} for p in im]
    for t in range(4):
        for m in ([GM[0]] if GM[0] else ["gemini-pro-latest","gemini-3.8-flash","gemini-3.7-flash"]):
            try:
                q=urllib.request.Request(f"https://generativelanguage.googleapis.com/v1beta/models/{m}:generateContent",data=json.dumps({"contents":[{"parts":parts}]}).encode(),headers={"Content-Type":"application/json","x-goog-api-key":KEY})
                d=json.load(urllib.request.urlopen(q,timeout=240)); GM[0]=m; return "".join(p.get("text","") for p in d["candidates"][0]["content"]["parts"])
            except Exception as e: err=f"{m}: {e}"; print("gemini",err[:120])
        time.sleep(20)
    raise RuntimeError(err)
JU={"astra63":(codex,"gpt-6.3-astra"),"sol62":(codex,"gpt-6.2-sol"),"gemini":(gemini,"")}
style=os.path.join(J,"style.png"); shutil.copy("m/style.png",style)
ASK="""You judge 3D models for a friendly hand-painted fantasy tower defence game on Roblox (players 9-13, mostly on phones).
Picture 1 shows four towers of the game, for style only. Pictures 2-4 show ONE candidate tower: {what} (a large view, a sheet of all
four sides, and a view at the size a phone player sees it). Judge only the candidate, strictly: 10 = best-selling
professional game art, 5 = clearly amateur. Give half points. Reply with JSON only:
{{"phone": 0-10 (reads at phone size, clear what it is), "shape": 0-10 (silhouette, proportions, chunky detail),
"paint": 0-10 (hand-painted surfaces, light and dark, colour), "all_sides": 0-10 (looks finished from every side),
"fit": 0-10 (fits beside the towers in picture 1), "best": "strongest point, max 12 words", "weakest": "weakest point, max 12 words"}}"""
WHAT={"claude":"a bell tower whose toll stuns enemies","astra":"a bell tower whose toll stuns enemies","tripo_well":"a mana well that pays the player mana","tripo_drum":"a war drum that makes nearby defenders faster"}
PAIR="""Two artists built the same brief for a friendly hand-painted fantasy tower defence game on Roblox (players 9-13, mostly on
phones): a bell tower whose toll stuns enemies. Picture 1 shows four towers already in the game, for style. Pictures 2-4 are model A
(large view, all four sides, phone size), pictures 5-7 are model B (same views). Which one should go into the game? Reply with JSON
only: {"winner": "A" or "B", "margin": 1-3 (1 = close, 3 = clear), "why": "max 20 words", "loser_does_better": "max 12 words"}"""
js=lambda t: json.loads(re.search(r"\{.*\}",t,re.S).group(0))
def one(j,k,r):
    f,m=JU[j]
    for t in range(2):
        try: return ("score",j,k,js(f(m,ASK.format(what=WHAT[k]),[style]+pics(k))))
        except Exception as e: err=str(e)
    return ("fail",j,k,err[-200:])
def duel(j,flip):
    f,m=JU[j]; a,b=("astra","claude") if flip else ("claude","astra")
    for t in range(2):
        try:
            d=js(f(m,PAIR,[style]+pics(a)+pics(b))); d["winner"]={"A":a,"B":b}[d["winner"]]; d["first"]=a; return ("duel",j,None,d)
        except Exception as e: err=str(e)
    return ("fail",j,"duel",err[-200:])
jobs=[(one,(j,k,r)) for j in JU for k in SRC for r in range(3)]+[(duel,(j,i%2==1)) for j in JU for i in range(6)]
random.shuffle(jobs)
with ThreadPoolExecutor(6) as ex: R=list(ex.map(lambda x:x[0](*x[1]),jobs))
json.dump(dict(results=R,gemini=GM[0]),open("m/judge.json","w"),indent=1)
K=("phone","shape","paint","all_sides","fit")
for j in JU:
    for k in SRC:
        L=[r[3] for r in R if r[0]=="score" and r[1]==j and r[2]==k]
        if L: print(j,k,len(L),{q:round(statistics.mean(float(d[q]) for d in L),1) for q in K},"avg",round(statistics.mean(float(d[q]) for d in L for q in K),2))
for j in JU: print(j,"duels",[(r[3]["winner"],r[3]["margin"],"first" if r[3]["first"]==r[3]["winner"] else "second") for r in R if r[0]=="duel" and r[1]==j])
print("fails",[r for r in R if r[0]=="fail"][:5], len([r for r in R if r[0]=="fail"]),"gemini model",GM[0])
for r in R:
    if r[0]=="score" and r[2] in("claude","astra"): print(r[1],r[2],"+",r[3]["best"],"-",r[3]["weakest"])
for r in R:
    if r[0]=="duel": print(r[1],r[3]["winner"],r[3]["why"],"| loser better:",r[3]["loser_does_better"])
