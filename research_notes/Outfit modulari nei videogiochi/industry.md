# Modular character outfits and preventing clipping

## How do production pipelines hide covered body regions and author garments?

### Takeaway
The most robust baseline is to treat body visibility as part of outfit assembly: remove or hide covered body geometry rather than relying on transparent materials or hoping skinning prevents intersections. Higher-end layered systems can adapt underlying garments/body surfaces dynamically, but they add tooling and runtime cost.

### Cited Findings
- Unreal's modular-character workflow builds a character from swappable skeletal-mesh components, rather than replacing the entire character mesh; Epic describes this as more flexible and more efficient than swapping a full mesh. (Documentation page, UE 5.6; accessed 2026-12-15.) — [Epic: Working with Modular Characters](https://dev.epicgames.com/documentation/unreal-engine/working-with-modular-characters-in-unreal-engine?application_version=5.6)
- The 2025 GDC talk on Kingdom Come: Deliverance II describes a clothing system where stacked clothing caused clipping; its solution automatically adapts/shrinks lower layers using CPU ray casting. This is a production example of preserving layer combinations instead of simply hiding every underlying layer. (GDC 2025.) — [GDC Vault slides: Dressed to Quest](https://media.gdcvault.com/gdc2025/Slides/Molnar_Gabor_Dressed_to_Quest.pdf); [GDC Vault talk listing](https://gdcvault.com/play/1035519/Dressed-to-Quest-Achieving-Dynamic)
- Marvelous Designer's official Tides of Tomorrow case study describes using its sewing-pattern garment authoring to create clothing assets during production, then moving garments downstream for game use. (Publication date not stated on page; accessed 2026-12-15.) — [Marvelous Designer: Tides of Tomorrow](https://marvelousdesigner.com/learn/userspotlight/post/9aba618a803e4e5eb7adb3f7ac375ee9)
- Epic's modular workflow requires independently assembled mesh parts to align in the viewport; its example notes that correctly exported components should snap into position, otherwise they must be aligned manually. — [Epic modular characters](https://dev.epicgames.com/documentation/unreal-engine/working-with-modular-characters-in-unreal-engine?application_version=5.6)

### Inferences
- For a small outfit set or mobile game, authoring garment pieces over a consistent body and hiding covered body zones is a simpler, more deterministic baseline than runtime ray-cast garment adaptation.
- Body-region masks should be defined per garment/slot and combined by equipment state; exposed regions (neck, wrists, hands, ankles) need explicit seam rules to avoid gaps.
- Pattern-based tools are useful for garment silhouette and folds, but final real-time assets still need topology, skin weights, and fit validation in the target pose set.

### Gaps
- Public sources reviewed do not specify a universally adopted body-mask format or a standard set of body zones; these are project-specific pipeline choices.
- The accessible GDC listing and slides support the KCD2 method, but detailed algorithm parameters and measured costs were not independently verified.

## How should modular meshes share skeletons, and what are the runtime tradeoffs?

### Takeaway
Modular clothing normally follows the character's shared skeleton. In Unreal, the three documented assembly patterns trade setup simplicity against per-component animation/physics flexibility and render cost; runtime merging reduces recurring component rendering overhead but sacrifices morph-target support in the documented workflow.

### Cited Findings
- Unreal Leader Pose: child meshes follow one leader; quickest setup and minimum game-thread cost, but no independent animation/physics and higher render-thread cost. Children need the same matching bone structure; extra or omitted joints fall back to reference pose. — [Epic modular characters (UE 5.6)](https://dev.epicgames.com/documentation/unreal-engine/working-with-modular-characters-in-unreal-engine?application_version=5.6)
- Unreal Copy Pose From Mesh copies matching bones and leaves nonmatching bones in reference pose; it permits per-component animation graphs and lightweight physics, at higher game- and render-thread cost. Epic cautions that the source must tick before the child to avoid copying a stale frame. — [Epic modular characters (UE 5.6)](https://dev.epicgames.com/documentation/unreal-engine/working-with-modular-characters-in-unreal-engine?application_version=5.6)
- Unreal runtime skeletal-mesh merge incurs an initial construction cost but reduces recurring rendering cost by consolidating components. Epic's example compares three components on 50 characters (150 component draw calls) with merged characters (50); merged output uses the main mesh skeleton and does not support morph targets through the standard documented path. — [Epic modular characters (UE 5.6)](https://dev.epicgames.com/documentation/unreal-engine/working-with-modular-characters-in-unreal-engine?application_version=5.6)
- Unity defines Skinned Mesh Renderer as rendering deformable meshes, including meshes with bones/bind poses, blend shapes, or cloth; skinning weights and renderer configuration are part of the asset/runtime contract. — [Unity Skinned Mesh Renderer reference, Unity 6.0.6](https://docs.unity.com/en-us/engine/6000.6/manual/assets-and-media/asset-types/mesh/components-reference/class-skinned-mesh-renderer)

### Inferences
- A studio should standardize skeleton identity, rest pose, bone naming/hierarchy, coordinate transforms, and weight-transfer rules early; mismatches show up as seams, offsets, or reference-pose artifacts.
- Use leader-pose-style sharing for many simple outfit components where the body drives all motion; reserve copied poses or independent simulation for pieces that genuinely need secondary motion.
- Consider merging only when profiling shows draw-call/render-thread pressure and the outfit is stable enough to tolerate merge latency and morph-target constraints.

### Gaps
- No primary Unity source found in this pass documenting a complete end-to-end modular outfit assembly pattern comparable to Epic's page; the cited Unity reference covers renderer behavior, not a prescribed architecture.

## How are intersections corrected, and how should collision, corrective shapes, and LOD/runtime swapping be handled?

### Takeaway
There is no single fix for all intersections: use geometric removal/hiding for body under clothing, fit/skin-weight validation for deformation, corrective shapes for pose-specific failures, and physical collision/simulation only where visible cloth motion warrants its cost. LODs and runtime swaps must preserve silhouette and compatible section/body-visibility behavior.

### Cited Findings
- Unreal's KCD2 GDC slides describe CPU ray-cast adaptation of lower clothing layers to reduce clipping when garments are stacked. — [GDC Vault slides](https://media.gdcvault.com/gdc2025/Slides/Molnar_Gabor_Dressed_to_Quest.pdf)
- Unity blend shapes store alternate vertex shapes and interpolate their influence; they can be animated through the Skinned Mesh Renderer. This is a general mechanism suitable for authored corrective deformations, although Unity's cited documentation does not prescribe clothing-specific correctives. — [Unity: Work with blend shapes, 6000.5](https://docs.unity3d.com/6000.5/Documentation/Manual/BlendShapes.html)
- Epic's Skeletal Mesh LOD tools generate lower-detail variants, allow prioritizing bones and mesh sections during reduction, and expose edge locking and volumetric correction to help preserve structure/silhouette. — [Epic: Skeletal Mesh LODs](https://dev.epicgames.com/documentation/unreal-engine/skeletal-mesh-lods-in-unreal-engine)
- Epic's modular-character comparison states that Leader Pose has no independent physics; Copy Pose supports AnimDynamics/RigidBody; mesh merge supports physics but has other tradeoffs. This makes simulated collision a selective feature rather than a free universal clipping solution. — [Epic modular characters (UE 5.6)](https://dev.epicgames.com/documentation/unreal-engine/working-with-modular-characters-in-unreal-engine?application_version=5.6)

### Inferences
- Practical order of operations: (1) hide/remove covered body faces; (2) fit garment shell and skin weights against representative poses; (3) add corrective shapes for repeatable pose-specific failures; (4) add cloth collision/simulation only for motion that materially improves the result; (5) validate every LOD and equipment transition.
- Collision solves cloth movement and physical penetration only when simulation is active; it does not replace body-region culling for static/interior geometry.
- For low-cost characters, use discrete slot swaps plus garment-specific hide masks. For hero characters, layer adaptation or simulation can preserve more combinations, but expands authoring and runtime complexity.
- LODs should be authored or checked with the same outfit/body-occlusion rules as LOD0: simplification can change garment boundaries, reveal hidden skin, or create visible seams. Runtime swapping should update garment and covered-body state atomically to avoid one-frame exposure.

### Gaps
- The sources reviewed do not quantify a universal performance budget for corrective blend shapes, garment collision, or hide masks; costs depend on engine, platform, mesh count, and implementation.
- No authoritative source found here prescribing a standard runtime atomic swap/occlusion protocol across engines.

## Source dates and scope

Research accessed 2026-12-15. Epic pages are versioned UE 5.6/5.9 documentation; Unity renderer documentation is versioned 6000.6, blend-shape documentation 6000.5. GDC material is from 2025. Where a publisher page did not state a publication date, that is noted rather than inferred.
