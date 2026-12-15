import shutil, os
from PIL import Image, ImageEnhance
IMG='reviews/maps/img'
LM={'MagmaFortress':('magma_volcano',(150,120,110)),'CursedForest':('forest_keep',(120,150,120)),'CrystalCaves':('cave_geode',(80,70,150))}
# (view: (centre x, bottom y, height px))
PL={'hero':(395,82,80),'overview':(565,72,72)}
for m,(lm,fog) in LM.items():
    for v in ['hero','lane1','overview','lane4','lane7']:
        shutil.copy(f'{IMG}/beauty10b-{m}-{v}.jpg',f'{IMG}/mock13-{m}-{v}.jpg')
    src=Image.open(f'art/tripo_maps/{lm}/mv35_phone360.png').convert('RGBA')
    src=src.crop(src.getbbox())
    # haze to sit it back
    rgb=Image.blend(src.convert('RGB'),Image.new('RGB',src.size,fog),0.25)
    src=Image.merge('RGBA',(*rgb.split(),src.split()[3]))
    for v,(cx,by,h) in PL.items():
        bg=Image.open(f'{IMG}/mock13-{m}-{v}.jpg').convert('RGB')
        w=int(src.width*h/src.height); s=src.resize((w,h),Image.LANCZOS)
        bg.paste(s,(cx-w//2,by-h),s); bg.save(f'{IMG}/mock13-{m}-{v}.jpg',quality=92)
