#!/usr/bin/env python3
"""Arithmetic check of source-verified effect formulas; NOT Core Animation rendering."""
import json, math, pathlib, re
source=(pathlib.Path(__file__).resolve().parents[1]/'Sources/BCVTileView.m').read_text()
def constant(name):
    m=re.search(r'static const CGFloat '+name+r' = ([0-9.]+);',source)
    assert m,name
    return float(m.group(1))
scale=constant('kBCVEffectSizeScale')
ratio=constant('kBCVOrbitRadiusRatio')
minimum=constant('kBCVOrbitMinLineWidth')
line_ratio=constant('kBCVOrbitLineWidthRatio')
increase=constant('kBCVVisibleOrbitDiameterIncrease')
assert scale==1.40 and increase==4.0
# Tie the arithmetic below to the actual source; changes require updating this test.
for formula in [
    'round(tileSide * 0.72)',
    '(MIN(tileBounds.size.width, tileBounds.size.height) * 0.5 - 5.0) / 1.05',
    'CGFloat globeRadius = side * 0.209;',
    '_globe.lineWidth = MAX(1.4, side * 0.028);',
    '_pulseRing.lineWidth = MAX(0.7, side * 0.017) * kBCVEffectSizeScale;',
    'CGFloat rippleRadius = globeRadius + _globe.lineWidth * 0.75;',
    'CGFloat tailThickness = MAX(1.3, side * 0.038) * kBCVEffectSizeScale;',
    'CGFloat dotDiameter = MAX(2.3, side * 0.049) * kBCVEffectSizeScale;',
    'MAX(0.0, BCVEffectSafeRadius(self.bounds) - orbitRadius) * M_SQRT2 / 1.28',
    'MIN(1.72 * kBCVEffectSizeScale,',
    'BCVEffectSafeRadius(self.bounds) / rippleExtent) : 1.0;'
]:
    assert formula in source,formula

def geometry(tile,effect_scale):
    original=math.floor(tile*.72+.5)
    diameter=2*ratio*original+max(minimum,line_ratio*original)+increase
    side=(diameter-minimum)/(2*ratio)
    if side*line_ratio>minimum:
        side=diameter/(2*ratio+line_ratio)
    orbit=side*ratio
    safe=max(0,(tile/2-5)/1.05)
    dot=max(2.3,side*.049)*effect_scale
    tail=max(1.3,side*.038)*effect_scale
    halo=min(side*.154*effect_scale,max(0,safe-orbit)*math.sqrt(2)/1.28)
    stroke=max(.7,side*.017)*effect_scale
    extent=side*.209+max(1.4,side*.028)*.75+stroke/2
    pulse=max(1,min(1.72*effect_scale,safe/extent))
    visible_diameter=2*ratio*side+max(minimum,line_ratio*side)
    assert math.isclose(visible_diameter-(diameter-increase),4,abs_tol=1e-9)
    return {'dot':dot,'tail':tail,'halo':halo,'stroke':stroke,'pulse':pulse,
            'orbit':orbit,'safe':safe,'extent':extent}

for quarter in range(128,513): # 32..128pt at 0.25pt; not a device-size coverage claim.
    tile=quarter/4
    now=geometry(tile,scale);old=geometry(tile,1.2)
    assert now['orbit']+now['dot']/2 <= now['safe']+1e-9
    assert now['orbit']+now['tail']/2 <= now['safe']+1e-9
    assert now['orbit']+now['halo']/math.sqrt(2)*1.28 <= now['safe']+1e-9
    assert now['extent']*now['pulse'] <= now['safe']+1e-9
    assert math.isclose(now['dot']/old['dot'],scale/1.2)
    assert math.isclose(now['stroke']/old['stroke'],scale/1.2)
    assert now['halo'] >= old['halo']-1e-9
    assert now['extent']*now['pulse'] >= old['extent']*old['pulse']-1e-9
result={'arithmetic_only':True,'device_tested':False,'core_animation_rendered':False,
        'source_formulas_verified':True,'tile_sizes_checked':385,'range_pt':[32,128],
        'effect_scale':scale,'previous_scale':1.2,'increase_vs_3_0_percent':(scale/1.2-1)*100,
        'ripple_target_scale':1.72*scale,'compact_expansion_clamped':True,
        'visible_orbit_diameter_delta_pt':4}
print(json.dumps(result,indent=2))
