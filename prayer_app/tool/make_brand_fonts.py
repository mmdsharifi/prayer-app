import sys
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from fontTools import subset
src, out = sys.argv[1], sys.argv[2]
U = "U+0000-00FF,U+0100-017F,U+0131,U+0152-0153,U+02BB-02BF,U+02C6,U+02DA,U+02DC,U+1E0C-1E0D,U+1E24-1E25,U+1E62-1E63,U+1E6C-1E6D,U+1E92-1E93,U+2000-206F,U+20AC,U+2122,U+2190-2193,U+2212,U+2215,U+FEFF,U+FFFD"
# Usage: python3 -I tool/make_brand_fonts.py GoogleSansFlex[...].ttf OUT_DIR
# (source: github.com/google/fonts/tree/main/ofl/googlesansflex). Copy the
# weights listed in pubspec.yaml into assets/fonts.
names = {400:'Regular',500:'Medium',600:'SemiBold',700:'Bold',800:'ExtraBold'}
jobs = [('AppSans', 15, 14, [400,500,600,700,800]),
        ('AppSansRounded', 60, 36, [500,600,700,800])]
opts = subset.Options(); opts.layout_features = subset.Options().layout_features + ["tnum","case","ss01"]; opts.name_IDs=['*']; opts.notdef_outline=True
for fam, rond, opsz, ws in jobs:
    for w in ws:
        f = TTFont(src)
        f = instantiateVariableFont(f, {'wght':w,'ROND':rond,'opsz':opsz,'wdth':100,'slnt':0}, updateFontNames=False)
        s = subset.Subsetter(opts); s.populate(unicodes=subset.parse_unicodes(U)); s.subset(f)
        f['OS/2'].usWeightClass = w
        p = f"{out}/{fam}-{names[w]}.ttf"; f.save(p); print(p)
