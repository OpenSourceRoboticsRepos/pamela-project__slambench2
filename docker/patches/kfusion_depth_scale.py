#!/usr/bin/env python3
"""Patch benchmarks/kfusion/src/original/kfusion_library.cpp (cloned fork, not an upstream file).

KFusion's mm2metersKernel assumes depth in millimetres (/1000). The current TUM dataset-generator
stores raw TUM PNG depth (5000 units/m) and records the scale in DepthSensor::DisparityParams[0]
(0.0002 m/unit); the 2018 .slam files used 0.001 (mm). Without rescaling, depth is 5x too far and
KFusion never tracks (pose stays at the volume centre). This rescales the depth buffer to mm.
"""
import sys
p = sys.argv[1]
s = open(p).read()
old = """	if(target != nullptr) {
		memcpy(target, s->GetData(), s->GetSize());
		s->FreeData();
	}"""
new = """	if(target != nullptr) {
		memcpy(target, s->GetData(), s->GetSize());
		s->FreeData();
		if (target == (char*)inputDepth) { // [replication patch] rescale depth units to millimetres
			const float k = depth_sensor->DisparityParams[0] * 1000.0f;
			if (k > 0.0f && (k < 0.999f || k > 1.001f)) {
				const size_t n = (size_t)inputSize.x * inputSize.y;
				for (size_t i = 0; i < n; i++) inputDepth[i] = (uint16_t)(inputDepth[i] * k + 0.5f);
			}
		}
	}"""
assert s.count(old) == 1, "pattern not found"
open(p, "w").write(s.replace(old, new))
print("patched", p)
