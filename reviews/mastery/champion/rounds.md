- round 1: shape loop result, kit bake (no repaint yet)
  IoU 88.4%  width profile off 11.7%  region colour dE 19.2  (pixel dE 63.1)  detail 7.2% vs picture 14.7% (ratio 0.49)  not yet  [pass: IoU >= 90%, region dE <= 10.0, detail ratio 0.85-1.3]
  bands (dE, lightness picture/model): roof 12 (L 47/54)  lookout 19 (L 41/51)  wall 8 (L 48/51)  footing 13 (L 60/71)
- round 2: cloth as a flat blue (the kit's cloth texture ignored the tint and baked grey)
  IoU 88.4%  width profile off 11.7%  region colour dE 16.6  (pixel dE 57.0)  detail 8.8% vs picture 14.7% (ratio 0.60)  not yet  [pass: IoU >= 90%, region dE <= 10.0, detail ratio 0.85-1.3]
  bands (dE, lightness picture/model): roof 9 (L 47/49)  lookout 12 (L 41/45)  wall 4 (L 48/49)  footing 13 (L 60/71)
- round 3: Codex repaint of the model's own four views, projected; gold kept flat (gold-trim rule); colour grade by material
  IoU 88.4%  width profile off 11.7%  region colour dE 11.7  (pixel dE 52.0)  detail 11.3% vs picture 14.7% (ratio 0.77)  not yet  [pass: IoU >= 90%, region dE <= 10.0, detail ratio 0.85-1.3]
  bands (dE, lightness picture/model): roof 2 (L 47/48)  lookout 4 (L 41/42)  wall 4 (L 48/48)  footing 14 (L 60/71)
- round 4: fewer rows, 3,600 budget, swallowtail lower, cloth and bar narrower; gold sheet graded to the picture's gold (still flat)
  IoU 87.6%  width profile off 10.7%  region colour dE 12.5  (pixel dE 55.2)  detail 11.9% vs picture 14.7% (ratio 0.81)  not yet  [pass: IoU >= 90%, region dE <= 10.0, detail ratio 0.85-1.3]
  bands (dE, lightness picture/model): roof 5 (L 47/50)  lookout 3 (L 41/43)  wall 1 (L 48/48)  footing 21 (L 60/78)
- round 5: emblem and trim lifted off the cloth (an arm had sunk into the coarse grid), 18 columns; repaint + grade
  IoU 87.5%  width profile off 10.7%  region colour dE 14.7  (pixel dE 59.1)  detail 11.7% vs picture 14.7% (ratio 0.80)  not yet  [pass: IoU >= 90%, region dE <= 10.0, detail ratio 0.85-1.3]
  bands (dE, lightness picture/model): roof 7 (L 47/52)  lookout 9 (L 41/45)  wall 1 (L 48/49)  footing 21 (L 60/78)
- round 6: gold painted by the repaint (Astra: flat gold read as yellow blocks), graded to the picture's gold
  IoU 87.5%  width profile off 10.7%  region colour dE 14.6  (pixel dE 59.4)  detail 13.0% vs picture 14.7% (ratio 0.88)  not yet  [pass: IoU >= 90%, region dE <= 10.0, detail ratio 0.85-1.3]
  bands (dE, lightness picture/model): roof 6 (L 47/51)  lookout 10 (L 41/45)  wall 2 (L 48/49)  footing 13 (L 60/71)
- round 7: chunky gold cap under the ball (it had been cut to a washer); repaint, painted gold, grade
  IoU 77.9%  width profile off 15.8%  region colour dE 17.1  (pixel dE 65.5)  detail 14.7% vs picture 14.7% (ratio 0.99)  not yet  [pass: IoU >= 90%, region dE <= 10.0, detail ratio 0.85-1.3]
  bands (dE, lightness picture/model): roof 5 (L 47/50)  lookout 10 (L 41/45)  wall 1 (L 48/49)  footing 13 (L 60/72)
- round 8: chunky gold cap 0.26 under the ball, pole and bar 0.12 lower so the whole keeps the picture's proportions; repaint, painted gold, grade
  IoU 84.3%  width profile off 12.9%  region colour dE 16.8  (pixel dE 61.9)  detail 14.0% vs picture 14.7% (ratio 0.95)  not yet  [pass: IoU >= 90%, region dE <= 10.0, detail ratio 0.85-1.3]
  bands (dE, lightness picture/model): roof 8 (L 47/52)  lookout 10 (L 41/45)  wall 3 (L 48/49)  footing 15 (L 60/72)
