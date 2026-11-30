- round 1: shape loop result, kit bake (no repaint yet)
  IoU 87.0%  width profile off 11.0%  region colour dE 24.7  (pixel dE 58.7)  detail 8.9% vs picture 12.2% (ratio 0.72)  not yet  [pass: IoU >= 90%, region dE <= 10.0, detail ratio 0.85-1.3]
  bands (dE, lightness picture/model): roof 20 (L 41/51)  lookout 27 (L 40/54)  wall 18 (L 41/49)  footing 13 (L 38/34)
- round 2: cloth as a flat blue (the kit's cloth texture ignored the tint and baked grey)
  IoU 87.0%  width profile off 11.0%  region colour dE 23.4  (pixel dE 52.3)  detail 9.6% vs picture 12.2% (ratio 0.78)  not yet  [pass: IoU >= 90%, region dE <= 10.0, detail ratio 0.85-1.3]
  bands (dE, lightness picture/model): roof 6 (L 41/46)  lookout 9 (L 40/47)  wall 12 (L 41/43)  footing 13 (L 38/34)
- round 3: Codex repaint of the model's own four views (prop_paint, views turned to -133), projected
  IoU 87.0%  width profile off 11.0%  region colour dE 15.6  (pixel dE 46.7)  detail 10.3% vs picture 12.2% (ratio 0.84)  not yet  [pass: IoU >= 90%, region dE <= 10.0, detail ratio 0.85-1.3]
  bands (dE, lightness picture/model): roof 3 (L 41/40)  lookout 7 (L 40/41)  wall 8 (L 41/40)  footing 6 (L 38/38)
- round 4: colour grade by material (mastery_grade: cloth, wood, gold, cream, iron)
  IoU 87.0%  width profile off 11.0%  region colour dE 13.1  (pixel dE 45.0)  detail 11.7% vs picture 12.2% (ratio 0.95)  not yet  [pass: IoU >= 90%, region dE <= 10.0, detail ratio 0.85-1.3]
  bands (dE, lightness picture/model): roof 1 (L 41/41)  lookout 6 (L 40/42)  wall 5 (L 41/42)  footing 13 (L 38/41)
- round 5: fewer cloth rows (no decimation of the emblem), 3,600 triangle budget, repaint + grade
  IoU 86.9%  width profile off 11.1%  region colour dE 12.9  (pixel dE 45.4)  detail 12.3% vs picture 12.2% (ratio 1.00)  not yet  [pass: IoU >= 90%, region dE <= 10.0, detail ratio 0.85-1.3]
  bands (dE, lightness picture/model): roof 2 (L 41/43)  lookout 7 (L 40/42)  wall 5 (L 41/43)  footing 15 (L 38/40)
