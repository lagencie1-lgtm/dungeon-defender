s=open("m/judge.py",encoding="utf8").read().split("jobs=[(one")[0]
exec(s); SRC["star"]="final/star"
def d2(j,flip):
    f,m=JU[j]; a,b=("star","claude") if flip else ("claude","star")
    for t in range(2):
        try:
            d=js(f(m,PAIR.replace("Two artists built the same brief","Two versions of one tower"),[style]+pics(a)+pics(b))); d["winner"]={"A":a,"B":b}[d["winner"]]; return j,d
        except Exception as e: err=str(e)
    return j,{"winner":"fail","why":err[-200:]}
with ThreadPoolExecutor(6) as ex: R=list(ex.map(lambda x:d2(*x),[(j,i%2==1) for j in ("astra63","sol62") for i in range(6)]))
json.dump(R,open("m/judge_star.json","w"),indent=1)
for r in R: print(r[0],r[1]["winner"],r[1].get("margin"),r[1]["why"],"| loser better:",r[1].get("loser_does_better"))
