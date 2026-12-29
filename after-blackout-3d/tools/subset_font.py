from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont
import sys
base=Path(__file__).resolve().parents[1]
src=Path(sys.argv[1] if len(sys.argv)>1 else "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc")
text=(base/"main.gd").read_text()
font=TTFont(src,fontNumber=2)
assert any("Noto Sans CJK SC" in n.toUnicode() for n in font["name"].names)
options=subset.Options()
options.name_IDs=["*"]
options.name_legacy=True
options.name_languages=["*"]
s=subset.Subsetter(options=options)
s.populate(text=text)
s.subset(font)
for n in font["name"].names:
    old=n.toUnicode()
    new=old.replace("Noto Sans CJK SC","Station Sans SC").replace("NotoSansCJKsc","StationSansSC")
    if new!=old:
        n.string=new.encode(n.getEncoding())
font.save(base/"assets/StationSans.otf")
