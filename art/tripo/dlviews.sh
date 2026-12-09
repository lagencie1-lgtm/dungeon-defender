#!/bin/sh
# dlviews.sh <id> <front_url> <left_url> <back_url> <right_url>: Tripo-made views into <id>/views + a check sheet
cd "$(dirname "$0")" || exit 1
id=$1; shift; mkdir -p $id/views
for v in front left back right; do curl -s -o $id/views/$v.jpg "$1"; shift; done
python -c "
from PIL import Image
ims=[Image.open('$id/views/'+v+'.jpg').convert('RGB') for v in ['front','left','back','right']]
s=256; sheet=Image.new('RGB',(s*4,s),'white')
for i,im in enumerate(ims): im.thumbnail((s,s)); sheet.paste(im,(i*s,0))
sheet.save('$id/views/sheet.png')"
stat -c "%n %s" $id/views/*.jpg
