"""Inspect scenario causality from actual PreScan SELF + Simulink observation logs."""
import csv,sys
from pathlib import Path
p=Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1]/'evidence'/'fault'/'link0_radar0.csv'
with p.open(newline='',encoding='utf-8') as f:r=list(csv.DictReader(f))
def row(t):return min(r,key=lambda q:abs(float(q['time_s'])-t))
for t in (0,10,11.9,12,12.05,12.2,13,14.5,16,20,25,30,35):
 if t>float(r[-1]['time_s']):continue
 q=row(t)
 print('t=%5s leadV=%6.2f egoV=%6.2f gap=%7.2f range=%7.2f msg=%s mode=%s a=%5.2f' %
 (q['time_s'],float(q['lead_v_mps']),float(q['ego_v_mps']),float(q['true_bumper_gap_m']),
 float(q['proxy_range_m']),q['denm_valid'],q['planner_mode'],float(q['planned_accel_mps2'])))
print('points',len(r),'min gap',min(float(q['true_bumper_gap_m']) for q in r),
      'range valid',sum(float(q['proxy_range_m'])>0 for q in r),
      'mode pre-event',sum(float(q['planner_mode'])>0 and float(q['time_s'])<12 for q in r))
