"""Cross-check six final 40 s PreScan SELF × Simulink traces, no plotting or simulation."""
import csv
import math
from pathlib import Path

root = Path(__file__).resolve().parents[1] / 'evidence' / 'fault'
cases = ['link0_radar0', 'link1_radar0', 'link2_radar0',
         'link4_radar0', 'link0_radar3', 'link3_radar0']
keys = ('time_s', 'ego_x_m', 'ego_v_mps', 'lead_x_m', 'lead_v_mps',
        'true_bumper_gap_m', 'planned_accel_mps2', 'planner_mode',
        'denm_rx_event', 'proxy_target_id')
print('case,points,lead_v_at_12,ego_v_at_12,gap_at_12,min_gap,lead_end_v,ego_end_v,first_rx_after_12,first_mode_after_12,emergency_samples_after_35')
for case in cases:
    with (root / (case + '.csv')).open(encoding='utf-8', newline='') as file:
        rows = list(csv.DictReader(file))
    assert len(rows) == 4001, (case, len(rows))
    data = [{k: float(row[k]) for k in keys} for row in rows]
    assert all(all(math.isfinite(v) for v in row.values()) for row in data), case
    assert all(abs(row['time_s'] - i * .01) < 1e-7 for i, row in enumerate(data)), case
    assert all(row['true_bumper_gap_m'] > 0 for row in data), case
    at12 = data[1200]
    rx = next((r['time_s'] for r in data[1200:] if r['denm_rx_event'] > 0), float('nan'))
    mode = next((r['time_s'] for r in data[1200:] if r['planner_mode'] > 0), float('nan'))
    late = sum(r['planner_mode'] == 2 for r in data[3500:])
    parts = [case, len(data), at12['lead_v_mps'], at12['ego_v_mps'],
             at12['true_bumper_gap_m'], min(r['true_bumper_gap_m'] for r in data),
             data[-1]['lead_v_mps'], data[-1]['ego_v_mps'], rx, mode, late]
    print(','.join(str(round(x, 6)) if isinstance(x, float) else str(x) for x in parts))
