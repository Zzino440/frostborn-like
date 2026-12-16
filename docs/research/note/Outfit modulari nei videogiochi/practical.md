# Practical character clothing construction strategies

## Whole outfit vs. slot modularity

### Takeaway
Use slot modularity when runtime equipment changes independently, but constrain combinations with explicit compatibility and layer rules. Whole outfits are cheaper to author and validate when they are bespoke sets; a hybrid (modular five slots plus a few full-set exceptions) preserves equipment choice without requiring every item to work with every other item.

### Cited Findings
- Epic's Mutable FAQ says its deeper customization/performance tooling may be unnecessary for projects needing only interchangeable parts and real-time color changes; Mutable targets deeper customization. This supports avoiding a bespoke customization framework when the game's needs are modest. [Epic Mutable FAQ](https://dev.epicgames.com/documentation/unreal-engine/mutable-faq-in-unreal-engine?application_version=5.7)
- S&box documents a constrained system: shirts and jackets occupy two torso layers, trousers tuck under shirts, shoes under trousers; full-body outfits are exceptions that do not combine with other garments. [S&box clothing layering](https://sbox.game/dev/doc/assets/clothing/layering-clothing)
- A GDC presentation on Far Cry: Primal describes the combinatorial risk of ad-hoc compatibility links: artists cannot inspect all possible combinations; their pipeline groups approved combinations into generators. [GDC Character Pipeline slides](https://media.gdcvault.com/gdc2017/Presentations/Lalleve_CharacterPipeline.pdf)
- An older GDC APB customization presentation reports that customization consumed roughly half the graphics team's workload and significant memory/CPU/GPU resources in that particular large online game; it explicitly recommends sorting out the art pipeline first. This is a warning, not a transferable estimate for a small project. [GDC APB slides](https://media.gdcvault.com/gdc10/slides/Sciglio_Maurizio_APBCustomisationSystem.pdf)

### Inferences
- For a small game with five slots, define slot ownership and simple layer priorities centrally; permit only the combinations the art pipeline can actually validate.
- Offer complete outfit sets as an explicit exception/override (e.g. a one-piece suit occupies torso+legs and disallows conflicting items), rather than duplicating every possible combination as a whole-character mesh.
- Validate representative and worst-case combinations, not the theoretical Cartesian product of all inventory items.

### Gaps
- Public sources do not provide a reliable person-hours comparison between whole outfits and modular pieces for a small stylized game. It depends on asset count, reuse, and visual fidelity.

## Layering, body hiding, and mesh intersections

### Takeaway
For fixed proportions, author garments against the exact production body and skeleton, use a small number of deterministic clothing layers, and hide body regions underneath opaque clothing. This addresses both visible skin poke-through and unnecessary hidden geometry; it does not eliminate garment-to-garment clipping at cuffs, waist, neck, or animation extremes, which still needs testing and authored rules.

### Cited Findings
- Epic's Mutable tutorial explicitly uses a clipping volume to remove body faces under a jacket and says unseen-mesh removal can also fix clipping between garment layers and simplify authoring because garments need not match perfectly, including during animation. [Epic: Remove Unseen Mesh Parts](https://dev.epicgames.com/community/learning/tutorials/DPO8/unreal-engine-mutable-remove-unseen-mesh-parts)
- The Unreal Mutable clothing tutorial starts from a body plus separate skinned jacket, pants, and boots and then removes unseen parts. [Epic: Add Mesh-Based Cloth Pieces](https://dev.epicgames.com/community/learning/tutorials/W4WD/unreal-engine-mutable-add-mesh-based-cloth-pieces-to-a-character)
- The research paper *Geometric Diversity for Crowds on the GPU* describes precomputed outfit visibility metadata and removing occluded body faces; in its tested setup, culling body regions known to be occluded increased rendering performance by approximately 20%. That result is specific to its crowd renderer and should not be assumed for this game. [Paper PDF](https://naos-be.zcu.cz/server/api/core/bitstreams/827c9e84-76d7-4d99-a050-6d1e06b25e37/content)
- Marvelous Designer's official animation guidance recommends deleting invisible/unnecessary layers and reducing mesh density on inner layers; it also recommends attaching/pinning vulnerable garment areas and checking behavior during animation. [Marvelous Designer: Garment Animation Making](https://support.marvelousdesigner.com/hc/en-us/articles/47358255571609-ANIMATION-MODE-Garment-Animation-Making)
- The official MD layer guide uses layer values to control which overlapping patterns sit inward/outward during simulation. [Marvelous Designer: Use Layer](https://support.marvelousdesigner.com/hc/en-us/articles/47358288780441-Use-Layer-Drape-Additional-Garment)
- GDC's 2027 Crimson Desert session description identifies wearing-order clipping resolution as a key part of a freely mixable layered-clothing pipeline. The session listing describes the topic but is not yet a published technical result. [GDC session listing](https://schedule.gdconf.com/session/character-clothing-systems-in-crimson-desert-from-art-to-engine/923993)

### Inferences
- Prefer author-time body hide groups/masks keyed to stable body regions (e.g. torso, upper legs, lower legs, feet, hands) over transparency wherever possible. A clothing item can declare which regions it hides; the equipped outfit computes the union of those regions.
- Keep small exposed transition areas (neck, wrists, ankles) on the body or included in the clothing mesh, so hide boundaries do not leave gaps.
- A static five-slot game does not need procedural cloth collision. Model layer-compatible hems/overlaps and test the project's actual locomotion/combat clips; use simple bone motion or authored animation for dangling pieces if needed.
- Body hiding prevents body-through-clothes but cannot resolve two clothing meshes intersecting each other. Define allowed order (inner shirt → outer torso/armor; trousers → boots) and make exceptions explicit.

### Gaps
- No reliable source establishes a universal best hide-mask granularity. Coarse zones are cheaper to author; fine zones preserve more visible skin. Choose against the game's actual garment designs and inspect boundaries in motion.
- The cited performance figure is from a crowd-specific academic technique, not a mobile single-player benchmark.

## Authoring burden, automation, and recommended pipeline

### Takeaway
Modularity shifts work into consistency: shared skeleton/rest pose/weights, slot boundaries, fit, hide metadata, and combination QA. Automation is most useful for repetitive checks and application of known rules—not for deciding whether a garment looks good. For the described stylized isometric game, use the existing fixed body as the canonical fit mannequin and a hybrid five-slot system with per-item hide zones, ordered layers, and automated checks.

### Cited Findings
- Godot's `MeshInstance3D` skinning requires compatible bone indices/names and rest data; the engine's animation acts on the shared `Skeleton3D`, while the mesh follows it. A Godot-specific implementation walkthrough explains the interchange requirements and using a `BoneAttachment` for rigid pieces. [Godot modular clothing Q&A](https://gamedev.stackexchange.com/questions/205470/how-to-swap-skinned-meshes-for-a-customizable-character-in-godot)
- Meshy/Marvelous-style modular authoring is not automatic: the modular wearable workflow requires garments to be rigged to the base rig, and notes that replaced body slots may need visible skin included in the wearable. [Stellar Game Assets: Creating Custom Wearables](https://stellarassetstudio.com/2024/04/02/modular-characters-creating-custom-wearables)
- Marvelous Designer's official guidance describes a pattern → sew → simulate → refine workflow and supports layered garments; its animation guidance calls for reducing hidden inner-layer detail and checking movement. [MD layering tutorial](https://support.marvelousdesigner.com/hc/en-us/articles/47358198497305-Suit-Pants-Shirt-Jacket-and-Layering) · [MD animation guidance](https://support.marvelousdesigner.com/hc/en-us/articles/47358255571609-ANIMATION-MODE-Garment-Animation-Making)
- A GDC production-pipeline talk describes large source scenes and shared-skeleton coordination as sources of artist contention, and demonstrates breaking work into manageable, approved combination groups. [GDC Character Pipeline slides](https://media.gdcvault.com/gdc2017/Presentations/Lalleve_CharacterPipeline.pdf)
- In this project's own established pipeline, clothing is split into five slots, authored to fixed joint limits, and checked by `tools/blender/wear_check.py`; body region names and each garment's `hides` data are checked by `tools/godot/check_character.gd`. These are project facts from the repository instructions, not external research claims.

### Inferences
- Recommended architecture: keep the current five runtime slots and common rig; each garment stores slot, hide-region set, layer/compatibility rules, and any visible skin it must supply. At equip time, replace the slot item, resolve allowed layers, and apply the union of hide regions to body meshes. Avoid merging meshes at runtime unless profiling shows draw calls are a problem.
- Treat every approved body revision as a compatibility boundary. If proportions or body topology change, recheck affected wearables; fixed proportions avoid the additional morph/size variants that would multiply fit work.
- Automate predictable failure checks: required body-region names, valid hide-region identifiers, expected slot boundaries/length limits, skeleton compatibility, and a small set of scene/animation previews. Keep visual approval human-led.
- Use whole-outfit meshes only for designs that fundamentally cross several slots (one-piece garments) or are intentionally non-combinable; make those items claim all relevant slots so runtime rules remain simple.
- This recommendation fits the project's existing five-slot runtime equipment and fixed proportions: it preserves player equipment choice while limiting the main cost—cross-item clipping and fit QA—to a defined layer graph. Prioritize silhouette and readability over physically simulated folds because the camera is isometric and the target is mobile.

### Gaps
- There is little independent published evidence comparing these exact strategies for stylized isometric mobile games. The recommendation is a synthesis of engine/pipeline documentation and the project's stated constraints, not a measured benchmark.
- No external benchmark was found for the draw-call or GPU cost of five separately rendered garment meshes on this specific Godot mobile renderer. Profile the actual character before introducing mesh merging or more complex culling.
