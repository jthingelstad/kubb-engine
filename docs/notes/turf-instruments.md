# Measuring the give of rooted turf

The grass contact work for 1.8.0 needs a pressure law that can support a resting piece of wood, dissipate energy on a first impact and retain an imprint. Guided vertical instruments let us check candidate laws against independent measurements before putting them into a throw. These Lua tools run from the repository root on any machine with Lua 5.4. No game, seed or random input is involved.

## What the ground measurements constrain

Crum, Wolff and Becker pressed a circular plunger into a putting green and unloaded it. At a mean pressure of 17 psi it compressed 0.28 inches and retained a 0.20 inch mark. Figure 6 also gives higher-pressure loading and unloading paths. The first soft region extends through roughly 5 mm. The points in `tools/turfprofile.lua` are approximate readings from the figure, including a ±0.01 inch reading uncertainty for the unloaded intercepts. The test measures thatch and underlying mineral soil together. [Field report, figures 6 and 12](https://archive.lib.msu.edu/tic/rpr/1999/72275,%20Michigan%20State,%20Crum.PDF)

The candidate in `tools/turfhalfspace.lua` puts a permanently compressible mat over an elastic substrate. For a circular flat punch of radius a under pressure p, a deep substrate of reduced modulus E* contributes a mean indentation of πap/(2E*). Subtracting that displacement from the field curve estimates the local mat response. At new pressure maxima the mat follows the measured envelope. Between a previous peak and its unloaded intercept it follows a quadratic approximation. On this model an immediate cycle below the previous maximum retraces the same path. The broad deep unloading slopes suggest a trial E* of about 15–20 MPa if the mineral accounts for all recoverable compliance. Stiffer mineral with a more compliant mat is also plausible. [Field report](https://archive.lib.msu.edu/tic/rpr/1999/72275,%20Michigan%20State,%20Crum.PDF)

For the instrument solve, concentric annuli share load through the elastic substrate. In the deep case we use Boussinesq compliance. In the finite case the soil is bonded to a rigid base. Displacement under one annulus depends on the force under its neighbors. The resulting symmetry gives the substrate a stored energy of ½ Fᵀ C F. The local mat retains its peak state between impacts. Steel face geometry, mass, drop height and static preload belong to the instrument. The calculation omits soil wave inertia and recovery between drops. The F355 preloads to 6.8 kPa, then drops onto the current surface at the theoretical impact speed. The model uses its nominal flat area and a four-pole 1650 Hz Butterworth accelerometer channel. The Clegg and AAA results use the unfiltered acceleration. [ASTM F355 baseline and drop procedure](https://www.normsplash.com/Samples/ASTM/175764354/ASTM-F355-16e1-en.pdf) · [F355-95, section 6.3.1](https://www.iteh.us/catalog/standards/astm/c6a139e1-a1e6-4ba5-a029-1c942cc4faec/astm-f355-95) [Sneddon’s punch solutions](https://doi.org/10.1016/0020-7225(65)90019-4) · [Style and Dufresne, equation 7](https://arxiv.org/pdf/1203.1654)

## What independent impacts say

| Measurement | Observed on natural grass | Deep substrate at 20 MPa | Bonded at 30 mm, 20 MPa |
| --- | ---: | ---: | ---: |
| 2.25 kg Clegg peak deceleration, first drop | 50.4–84.1 g | 61.1 g | 62.6 g |
| 9.1 kg F355 peak deceleration, mean of drops 2 and 3 | 83.3–88.3 g | 114.6 g | 131.6 g |
| AAA energy return, mean of drops 2 and 3 | 39.22 ± 6.76% | 52.09% | 41.46% |
| AAA vertical deformation, same impacts | 5.29 ± 0.83 mm | 5.18 mm | 4.33 mm |
| AAA force reduction, same impacts | 49.69 ± 6.33% | 54.87% | 51.58% |

Penn State measured the two flat hammers on managed bluegrass plots. The F355 readings are means on unworn and worn plots in July. The Clegg range spans the season. The spring-loaded AAA results come from a separate study of natural soccer turf. These different sites expose how the candidate transfers across footprints and surfaces. The tools flag when a prediction extrapolates past the measured calibration curve. [Penn State methods and Table 8](https://plantscience.psu.edu/research/centers/ssrc/research/infill/surface-hardness-gmax) · [López-Fernández et al., Table 1](https://pure.coventry.ac.uk/ws/portalfiles/portal/29503083/Binder1.pdf) · [FIFA test methods 04a, 05a and 13](https://www.actglobal.com/research/fqp-handbook-of-test-methods-2015-v30-w-cover.pdf)

Changing E* through 15–30 MPa gives 111.0–118.6 g on the repeated heavy hammer for a deep substrate. Halving the time step to 5 µs and doubling the number of annuli to 48 preserves each reported F355 peak within 0.01 g. Filtering changes the repeated peak mean by less than 0.02 g. A shallow rigid support increases the discrepancy with the field readings. The shape and permanent deformation of the deeper loaded soil remain open for the Park law. The candidate is confined to these measurement tools.

## Reproduce

```sh
lua5.4 tools/turfplate.lua 48 2
lua5.4 tools/turfinstrument.lua clegg225 halfspace 10 20 24
lua5.4 tools/turfinstrument.lua f355 halfspace 10 20 24
lua5.4 tools/turfinstrument.lua aaa halfspace 10 20 24
lua5.4 tools/turfinstrument.lua clegg225 bonded 10 20 24 30
lua5.4 tools/turfinstrument.lua f355 bonded 10 20 24 30
lua5.4 tools/turfinstrument.lua aaa bonded 10 20 24 30
```

After the model name, the arguments specify time step in microseconds, E* in MPa and number of annuli. The bonded form also accepts thickness in mm and Poisson ratio (default 0.35). To test the role of the load footprint separately, `profile` applies the source pressure curve directly and `spread` scales the deep part of that curve with instrument diameter. These controls accept time step and unloading exponent (default 2). The instrument options also include a 0.5 kg Clegg dropped from 0.55 m (`clegg`) or 0.60 m (`clegg60`).

The plate check compares bare flat and spherical forces with the analytic solutions, tests reciprocity and positive elastic work, checks passivity on a mat loading cycle and recomposes the original calibration disk. With 48 annuli and spectral refinement 2, the bare force errors are −0.238% for the disk and +0.0025% for the sphere.
