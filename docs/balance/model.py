"""Run from repository root with Python 3.11. Unit codes: 0 curse, negative attack buff, positive heal, 1/2 guard."""
import csv, random, re, sys
from pathlib import Path
from collections import defaultdict, Counter
from statistics import mean

OUT = Path(__file__).parent
N = int(sys.argv[1]) if len(sys.argv)>1 else 3000
names = []
plans = []
for line in Path('game/run/journey.gd').read_text(encoding='utf8').splitlines():
    match = re.search(r'_enemy\("([^"]+)","[^"]+",(\d+),(\d+),\[([^\]]+)\],\[(.*)\]\)',line)
    if match:
        name,w,l,form,hands = match.groups()
        names.append(name)
        plans.append((int(w),int(l),form.split(','),[h.split(',') for h in re.findall(r'\[([^\]]+)\]',hands)]))
assert len(plans)==6
pools = [[0,1,2],[0,1,2],[3,4],[0,1,2],[0,1,2],[3,4],[0,1,2],[5]]
# Proposed victory threshold, extra enemy HP on one unit each turn
wins = [43,48,56,62,68,80,84,98]
boost = [7,8,7,12,13,14,15,15]
rewards = [6,6,7,7,8,8,9]
def fight(r,deck,s,e,mana,trial,policy,log):
    win,loss,form,hands = plans[e]
    if trial: win=wins[s]
    pile=deck.copy()
    r.shuffle(pile)
    guards=[x for x in pile if x in (1,2)][:4]
    for x in guards: pile.remove(x)
    a=[[x+2,x,x] for x in guards]+[None]*(4-len(guards))
    b=[[3,1] if x=='GUARD' else None for x in form]
    discard=[]
    def weight(side):
        return sum(u[0]*(1+i//2) for i,u in enumerate(side) if u)
    d=weight(a)-weight(b)
    for t in range(1,41):
        start=d
        hand=[]
        for _ in range(6 if policy=="提案六抽" else 5):
            if not pile:
                pile,discard=discard,[]
                r.shuffle(pile)
            if pile: hand.append(pile.pop())
        live=sum(x!=0 for x in hand)
        playable=min(hand.count(1)+hand.count(2),a.count(None))
        if any(a) or playable: playable+=sum(x<0 or x>=5 for x in hand)
        used=0
        for _ in range(mana):
            if d>=win: break
            units=[i for i in (2,3,0,1) if a[i]]
            choices=[x for x in hand if (x in (1,2) and None in a) or (units and (x<0 or x>=5))]
            if not choices: break
            if policy=='随机': x=r.choice(choices)
            else: x=max(choices,key=lambda x: 20 if x in (1,2) and not units else (4+x if x in (1,2) else x*2 if x>0 else -x))
            hand.remove(x)
            used+=1
            if x in (1,2):
                i=next(i for i in (2,3,0,1) if not a[i])
                a[i]=[x+2,x,x]
                d+=(x+2)*(1+i//2)
            else:
                discard.append(x)
                i=max(units,key=lambda j:(j//2,a[j][0]))
                if x>0:
                    a[i][0]+=x
                    d+=x*(1+i//2)
                else: a[i][1]-=x
        spell=d-start
        for u in sorted(filter(bool,a),key=lambda u:u[1]):
            if d>=win or not any(b): break
            def gain(i):
                return min(u[1],b[i][0])*(1+i//2)
            j=max((i for i,v in enumerate(b) if v and (i<2 or not b[i-2])),key=lambda i:(gain(i),b[i][0]<=u[1],b[i][1]))
            d+=gain(j)
            b[j][0]-=u[1]
            if b[j][0]<=0: b[j]=None
        mid=d
        acted=int(d<win)
        discard.extend(hand)
        curse=0
        if acted:
            for op in hands[(t-1)%len(hands)]:
                if d<=-loss: break
                if op=='CAST_CURSE':
                    deck.append(0)
                    discard.append(0)
                    curse+=1
                elif op=='GUARD':
                    if None in b:
                        j=b.index(None)
                        b[j]=[3,1]
                        d-=3*(1+j//2)
                elif any(b):
                    j=next(i for i,v in enumerate(b) if v)
                    if op=='HEAL':
                        b[j][0]+=5
                        d-=5*(1+j//2)
                    else:
                        assert op=='STRIKE'
                        b[j][1]+=3
            if trial and d>-loss:
                if not any(b): b[0]=[boost[s],1]
                else: next(v for v in b if v)[0]+=boost[s]
                d=weight(a)-weight(b)
            for j,v in enumerate(b):
                if d<=-loss or not any(a): break
                if not v: continue
                c=j%2
                i=next(k for k in (c,c+2,1-c,3-c) if a[k])
                d-=min(a[i][0],v[1])*(1+i//2)
                a[i][0]-=v[1]
                if a[i][0]<=0:
                    discard.append(a[i][2])
                    a[i]=None
        assert d==weight(a)-weight(b)
        log.append((t,start,live,playable,int(playable<mana),int(not playable),used,spell,mid-start,mid,acted,mid-d,d,curse,int(mid>=win),int(d<=-loss)))
        if d>=win or d<=-loss: return int(d>=win)
    return -1

def simulate(policy):
    trial=policy.startswith('提案')
    groups=defaultdict(list)
    turns=defaultdict(list)
    enemies=defaultdict(list)
    results=Counter()
    for seed in range(N):
        r=random.Random(seed+73001)
        route=[r.choice(p) for p in pools]
        deck=[1]*3+[-3]*4+[5]*3
        mana=3
        lamps=3
        for s,e in enumerate(route):
            attempt=0
            while lamps:
                attempt+=1
                log=[]
                n,z=len(deck),deck.count(0)
                won=fight(r,deck,s,e,mana,trial,policy,log)
                row=(attempt==1,n,z,mana,log[0][1],log[0][8],log[0][14],len(log),deck.count(0)-z,won==1,won==-1,log[-1][12])
                groups[s].append(row)
                enemies[s,e].append(row)
                for line in log: turns[s,line[0]].append(line[1:])
                if won: break
                lamps-=1
            if won!=1: break
            if s==7: results['通关']+=1; break
            deck.append(rewards[s] if trial and policy!="提案普通牌" else r.choice([1,-3,5]) if policy=='随机' else 1 if s==0 and policy=='先遣' else 5)
            if s==2:
                if policy=="提案无玉佩": deck[deck.index(5)]=7
                else: mana=4
            if s==5:
                if 0 in deck: deck.remove(0)
                else: deck[deck.index(1)]=2
        if won!=1: results['截尾' if won==-1 else '失败']+=1
    print(policy,results)
    for s,rows in groups.items():
        ts=[x for (k,t),ls in turns.items() if k==s for x in ls]
        acts=[x[10] for x in ts if x[9]]
        vals=[mean(col) for col in zip(*rows)]
        print(s+1,*[round(v,2) for v in [vals[2],vals[5],vals[6],vals[7],vals[9],mean(x[7] for x in ts),mean(acts or [0]),mean(x[3] for x in ts)]])
        stage.writerow([policy,s+1,len(rows),sum(x[0] for x in rows),*rnd(vals[1:]),*rnd([mean(x[7] for x in ts),mean(acts or [0]),mean(x[3] for x in ts),mean(x[4] for x in ts),mean(x[7]-x[10] for x in ts)])])
    for (s,t),ls in sorted(turns.items()):
        acts=[x[10] for x in ls if x[9]]
        turn.writerow([policy,s+1,t,len(ls),*rnd(map(mean,zip(*ls))),len(acts),round(mean(acts),5) if acts else ''])
    for (s,e),ls in sorted(enemies.items()):
        foe.writerow([policy,s+1,names[e],len(ls),*rnd(list(map(mean,zip(*ls)))[1:])])
    run.writerow([policy,N,results['通关'],results['失败'],results['截尾']])
def rnd(vals): return [round(v,5) for v in vals]
files=[]
def writer(name,header):
    f=(OUT/(name+'.csv')).open('w',newline='',encoding='utf-8-sig')
    files.append(f)
    w=csv.writer(f)
    w.writerow(header.split())
    return w
common='入场牌数 入场咒 费用 D0 首轮P 首杀率 轮数 新增咒 尝试胜率 截尾率 终局D'
stage=writer('stages','策略 关 尝试数 到达局数 '+common+' P均 敌行动均 缺牌率 全死手率 每轮净值')
foe=writer('enemies','策略 关 对手 尝试数 '+common)
turn=writer('turns','策略 关 轮 样本 起始D 非咒数 可用数 缺牌率 全死手率 实打数 出牌直接值 P 玩家后D 敌行动率 E 轮末D 新增咒 胜率 败率 敌行动次数 敌行动均')
run=writer('runs','策略 局数 通关 失败 截尾')
for p in sys.argv[2:] or ['随机','回春','先遣','提案','提案普通牌','提案无玉佩','提案六抽']: simulate(p)
for f in files: f.close()




