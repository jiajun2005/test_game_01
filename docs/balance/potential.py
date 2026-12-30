"""Exact opening-hand potential in a fixed combat benchmark, before turn cutoffs."""
from itertools import combinations
from statistics import mean
import csv
from pathlib import Path

def score(hand, mana):
    return sum(sorted(hand,reverse=True)[:mana])

def opening(deck,n,mana):
    return mean(score(h,mana) for h in combinations(deck,n))

with Path(__file__).with_name('potential.csv').open('w',newline='',encoding='utf-8-sig') as f:
    w=csv.writer(f)
    w.writerow('关 咒 费 标准首轮 增抽一张 增费一点 缺牌率 全死手率'.split())
    for s in range(8):
        mana=3+int(s>=3)
        for z in (0,1,2,3,4,6):
            deck=[3]*4+[10]*3+[12,12,14,14,16,16,18][:s]+[0]*z
            p=opening(deck,5,mana)
            hands=list(combinations(deck,5))
            values=[p+3,opening(deck,6,mana)-p,opening(deck,5,mana+1)-p,
                    mean(h.count(0)>5-mana for h in hands), mean(not any(h) for h in hands)]
            w.writerow([s+1,z,mana,*[round(v,5) for v in values]])
            if not z or (s==7 and z==3): print(s+1,z,values)
