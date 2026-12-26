#!/usr/bin/env python3
"""Small source edits for the large upstream files the overlay cannot replace whole.

The engine's settings table and RT host code are replaced by files under
`patches/`, as are `fsr_inputs.rs`, `fsr_masks.rs` and the new `fsr_rdna2.rs`.
The remaining FSR/Frame Generation changes are targeted edits below:
`hudless.rs` (HUDless capture and ring trim default on AMD), `fsr.rs`
(temporal history pause reset default on AMD, no per-frame Vec allocations),
`dlssfg.rs` (input copies sized to the frame region, context-make reset,
pool trim default on AMD, provider path log) and `fsrfg.rs` (motion-vector
size validation and fitted resource descriptions for RDNA 2 / FSR 3.1
fallback). `apps/bogdy/src/run.rs` keeps its two title-denoiser edits.
"""
import pathlib
import re
import sys


def substitute(path: pathlib.Path, pattern: str, replacement: str, what: str) -> None:
    text = path.read_text(encoding="utf-8")
    updated, count = re.subn(pattern, replacement, text, count=1, flags=re.DOTALL)
    if count != 1:
        raise SystemExit(f"{path}: expected one {what}, found {count}")
    path.write_text(updated, encoding="utf-8")
    print(f"patched {path}: {what}")


def replace_once(path: pathlib.Path, old: str, new: str, what: str) -> None:
    text = path.read_text(encoding="utf-8")
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"{path}: expected one {what}, found {count}")
    path.write_text(text.replace(old, new, 1), encoding="utf-8")
    print(f"patched {path}: {what}")


def main() -> None:
    root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "unpacked")
    gpu = root / "crates" / "bogdy-gpu" / "src"

    run = root / "apps" / "bogdy" / "src" / "run.rs"
    substitute(
        run,
        r'let setting = std::env::var\("BOGDY_TITLE_DENOISERS"\)\.unwrap_or_default\(\);',
        'let setting = bogdy_core::switches::var("BOGDY_TITLE_DENOISERS").unwrap_or_default();',
        "title denoiser switch reader",
    )
    substitute(
        run,
        r'\}\s*else if setting\.eq_ignore_ascii_case\("reflections"\)\s*\{',
        '} else if setting.eq_ignore_ascii_case("histories") {\n'
        '        ("BOGDY_TITLE_DENOISERS=histories", &[build.denoiser_histories])\n'
        '    } else if setting.eq_ignore_ascii_case("reflections") {',
        "histories denoiser mode",
    )

    hudless = gpu / "hudless.rs"
    replace_once(
        hudless,
        "//! FSR frame generation's UI exclusion (its `hudless` input), on AMD cards\n"
        "//! with `BOGDY_FSR_HUDLESS=1` only: where the interface is drawn into the",
        "//! FSR frame generation's UI exclusion (its `hudless` input), on AMD cards\n"
        "//! with `BOGDY_FSR_HUDLESS` (on by default on AMD/RDNA 2; `0`/`off` turns it off): where the interface is drawn into the",
        "hudless module comment",
    )
    replace_once(
        hudless,
        "/// `BOGDY_FSR_HUDLESS=1` (off by default, as in V2.1; AMD cards with FSR\n"
        "/// frame generation only): the colour without the interface is captured\n"
        "/// for FSR, in a ring of 6 textures; a copy FSR reads stays leased until\n"
        "/// the present's list has run ([`hold`]), and a copy of a list reset\n"
        "/// unsubmitted is let go ([`cancel`]). Off, with DLSS, or on another\n"
        "/// vendor's card: nothing is captured, as before.\n"
        "pub(crate) fn fsr_hudless() -> bool {\n"
        "    static ON: OnceLock<bool> = OnceLock::new();\n"
        "    *ON.get_or_init(|| {\n"
        "        let asked = parse_switch(bogdy_core::switches::var(\"BOGDY_FSR_HUDLESS\").as_deref()) == Some(true);\n"
        "        let amd = crate::vendor::card_vendor() == Some(crate::vendor::AMD);\n"
        "        let on = asked && amd;\n"
        "        tracing::info!(on, asked, amd, \"frame generation: colour without the interface for FSR, leased ring (BOGDY_FSR_HUDLESS)\");\n"
        "        on\n"
        "    })\n"
        "}",
        "/// `BOGDY_FSR_HUDLESS` (cyberpunk-rdna2: on by default on AMD/RDNA 2\n"
        "/// while FSR frame generation runs; `0`/`off` turns it off, as V2.1): the\n"
        "/// colour without the interface is captured for FSR, in a ring of 6\n"
        "/// textures; a copy FSR reads stays leased until the present's list has\n"
        "/// run ([`hold`]), and a copy of a list reset unsubmitted is let go\n"
        "/// ([`cancel`]). Off, with DLSS, or on another vendor's card: nothing is\n"
        "/// captured, as before.\n"
        "pub(crate) fn fsr_hudless() -> bool {\n"
        "    static ON: OnceLock<bool> = OnceLock::new();\n"
        "    *ON.get_or_init(|| {\n"
        "        let value = bogdy_core::switches::var(crate::fsr_rdna2::HUDLESS_VAR);\n"
        "        let amd = crate::vendor::card_vendor() == Some(crate::vendor::AMD);\n"
        "        let on = crate::fsr_rdna2::fsr_hudless_enabled(value.as_deref(), amd);\n"
        "        tracing::info!(\n"
        "            on,\n"
        "            amd,\n"
        "            value = value.as_deref().unwrap_or(\"default\"),\n"
        "            \"frame generation: colour without the interface for FSR, leased ring (BOGDY_FSR_HUDLESS; on by default on AMD)\"\n"
        "        );\n"
        "        on\n"
        "    })\n"
        "}",
        "hudless FSR switch default",
    )
    replace_once(
        hudless,
        "fn ring_trim() -> bool {\n"
        "    static ON: OnceLock<bool> = OnceLock::new();\n"
        "    *ON.get_or_init(|| {\n"
        "        bogdy_core::switches::var(\"BOGDY_FG_POOL_TRIM\").is_some_and(|v| matches!(v.trim(), \"1\" | \"on\" | \"true\" | \"yes\"))\n"
        "    })\n"
        "}",
        "fn ring_trim() -> bool {\n"
        "    static ON: OnceLock<bool> = OnceLock::new();\n"
        "    *ON.get_or_init(|| {\n"
        "        let value = bogdy_core::switches::var(crate::fsr_rdna2::POOL_TRIM_VAR);\n"
        "        crate::fsr_rdna2::pool_trim_enabled(value.as_deref(), crate::vendor::is_amd())\n"
        "    })\n"
        "}",
        "hudless ring trim default",
    )
    replace_once(
        hudless,
        "#[cfg(test)]\n"
        "#[test]\n"
        "fn should_capture_nothing_when_the_fsr_switch_is_off() {\n"
        "    // (The test process sets no BOGDY_FSR_HUDLESS and has no AMD card made.)\n"
        "    assert!(!fsr_hudless());\n"
        "    assert!(!wanted());\n"
        "    assert_eq!(parse_switch(Some(\"1\")), Some(true));\n"
        "    assert_eq!(parse_switch(Some(\"off\")), Some(false));\n"
        "    assert_eq!(parse_switch(Some(\"x\")), None);\n"
        "    assert_eq!(ring_first(false), 6);\n"
        "    assert_eq!(ring_first(true), RING_START);\n"
        "}",
        "#[cfg(test)]\n"
        "#[test]\n"
        "fn should_capture_nothing_when_the_fsr_switch_is_off() {\n"
        "    // (The test process sets no BOGDY_FSR_HUDLESS; on AMD the default is on.)\n"
        "    let amd = crate::vendor::card_vendor() == Some(crate::vendor::AMD);\n"
        "    assert_eq!(fsr_hudless(), amd);\n"
        "    assert!(!wanted());\n"
        "    assert_eq!(parse_switch(Some(\"1\")), Some(true));\n"
        "    assert_eq!(parse_switch(Some(\"off\")), Some(false));\n"
        "    assert_eq!(parse_switch(Some(\"x\")), None);\n"
        "    assert_eq!(ring_first(false), 6);\n"
        "    assert_eq!(ring_first(true), RING_START);\n"
        "}\n"
        "\n"
        "#[cfg(test)]\n"
        "#[test]\n"
        "fn should_default_hudless_and_trim_on_amd_only() {\n"
        "    assert!(crate::fsr_rdna2::fsr_hudless_enabled(None, true));\n"
        "    assert!(!crate::fsr_rdna2::fsr_hudless_enabled(Some(\"off\"), true));\n"
        "    assert!(!crate::fsr_rdna2::fsr_hudless_enabled(None, false));\n"
        "    assert!(crate::fsr_rdna2::pool_trim_enabled(None, true));\n"
        "    assert!(!crate::fsr_rdna2::pool_trim_enabled(Some(\"0\"), true));\n"
        "}",
        "hudless tests",
    )

    fsr = gpu / "fsr.rs"
    replace_once(
        fsr,
        "/// V2.8 (`BOGDY_UPSCALER_PAUSE_RESET=1`, off by default): after more than this without a\n"
        "/// dispatch (a pause menu, a loading screen, the map), the next one restarts the history: the\n"
        "/// old frames are of another picture, and blending them in smears the first frames back.\n"
        "/// Idea of a GPL-3.0 fork credited in NOTICE.md (clancy-larp e942f82); our own code.",
        "/// V2.8 (`BOGDY_UPSCALER_PAUSE_RESET`; cyberpunk-rdna2: on by default on AMD,\n"
        "/// `0`/`off` turns it off): after more than this without a dispatch (a pause\n"
        "/// menu, a loading screen, the map), the next one restarts the history: the\n"
        "/// old frames are of another picture, and blending them in smears the first\n"
        "/// frames back (ghosting). Idea of a GPL-3.0 fork credited in NOTICE.md\n"
        "/// (clancy-larp e942f82); our own code.",
        "FSR pause reset comment",
    )
    replace_once(
        fsr,
        "fn pause_reset_on() -> bool {\n"
        "    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();\n"
        "    *ON.get_or_init(|| std::env::var(\"BOGDY_UPSCALER_PAUSE_RESET\").is_ok_and(|v| v.trim() == \"1\"))\n"
        "}",
        "fn pause_reset_on() -> bool {\n"
        "    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();\n"
        "    *ON.get_or_init(|| {\n"
        "        let on = crate::fsr_rdna2::pause_reset_enabled(\n"
        "            bogdy_core::switches::var(crate::fsr_rdna2::PAUSE_RESET_VAR).as_deref(),\n"
        "            crate::vendor::is_amd(),\n"
        "        );\n"
        "        tracing::info!(\n"
        "            on,\n"
        "            \"upscaler: restart history after a pause of over 1 s (BOGDY_UPSCALER_PAUSE_RESET; on by default on AMD)\"\n"
        "        );\n"
        "        on\n"
        "    })\n"
        "}",
        "FSR pause reset default",
    )
    replace_once(
        fsr,
        "        // The host resources first: finding one may record the copy that\n"
        "        // fills an aliased input, which has to come before the transitions\n"
        "        // below (vodka-rdna 1.4.1-pre.2).\n"
        "        let host: Vec<_> = (0..7)\n"
        "            .map(|i| match i {\n"
        "                OUTPUT => crate::dlss::output_resource(list, named[i]),\n"
        "                _ if !masks.passes(i) => None,\n"
        "                _ => crate::dlss::input_resource(list, named[i]),\n"
        "            })\n"
        "            .collect();\n"
        "        // Each resource stated as the title states it, where that holds\n"
        "        // the runtime's use; else moved for the dispatch (module comment).\n"
        "        let needs = |i: usize| if i == OUTPUT { ffx::STATE_UNORDERED_ACCESS } else { ffx::STATE_COMPUTE_READ };\n"
        "        let moved: Vec<(usize, u32, u32)> = (0..7)\n"
        "            .filter(|&i| host[i].is_some() && crate::resource::host_side(named[i]).is_some())\n"
        "            .filter(|&i| title.resources[i].state & needs(i) == 0)\n"
        "            .map(|i| (i, ffx::legacy_state(title.resources[i].state), ffx::legacy_state(needs(i))))\n"
        "            .collect();\n"
        "        for &(i, from, to) in &moved {\n"
        "            crate::barriers::title_transition(list, named[i] as usize, u32::MAX, from, to);\n"
        "        }\n"
        "        let missing: Vec<usize> = REQUIRED.into_iter().chain([OUTPUT]).filter(|&i| host[i].is_none()).collect();",
        "        // The host resources first: finding one may record the copy that\n"
        "        // fills an aliased input, which has to come before the transitions\n"
        "        // below (vodka-rdna 1.4.1-pre.2).\n"
        "        let mut host: [Option<&windows::Win32::Graphics::Direct3D12::ID3D12Resource>; 7] = [None; 7];\n"
        "        for (i, slot) in host.iter_mut().enumerate() {\n"
        "            *slot = match i {\n"
        "                OUTPUT => crate::dlss::output_resource(list, named[i]),\n"
        "                _ if !masks.passes(i) => None,\n"
        "                _ => crate::dlss::input_resource(list, named[i]),\n"
        "            };\n"
        "        }\n"
        "        // Each resource stated as the title states it, where that holds\n"
        "        // the runtime's use; else moved for the dispatch (module comment).\n"
        "        let needs = |i: usize| if i == OUTPUT { ffx::STATE_UNORDERED_ACCESS } else { ffx::STATE_COMPUTE_READ };\n"
        "        let mut moved = [(0usize, 0u32, 0u32); 7];\n"
        "        let mut moved_count = 0usize;\n"
        "        for (i, slot) in host.iter().enumerate() {\n"
        "            if slot.is_some()\n"
        "                && crate::resource::host_side(named[i]).is_some()\n"
        "                && title.resources[i].state & needs(i) == 0\n"
        "            {\n"
        "                moved[moved_count] = (i, ffx::legacy_state(title.resources[i].state), ffx::legacy_state(needs(i)));\n"
        "                moved_count += 1;\n"
        "            }\n"
        "        }\n"
        "        let moved = &moved[..moved_count];\n"
        "        for &(i, from, to) in moved {\n"
        "            crate::barriers::title_transition(list, named[i] as usize, u32::MAX, from, to);\n"
        "        }\n"
        "        let mut missing_buf = [0usize; 4];\n"
        "        let mut missing_count = 0usize;\n"
        "        for i in REQUIRED.into_iter().chain([OUTPUT]) {\n"
        "            if host[i].is_none() {\n"
        "                missing_buf[missing_count] = i;\n"
        "                missing_count += 1;\n"
        "            }\n"
        "        }\n"
        "        let missing = &missing_buf[..missing_count];",
        "FSR dispatch fixed-size resource lists",
    )
    replace_once(
        fsr,
        "        for &(i, from, to) in &moved {\n"
        "            crate::barriers::title_transition(list, named[i] as usize, u32::MAX, to, from);\n"
        "        }",
        "        for &(i, from, to) in moved {\n"
        "            crate::barriers::title_transition(list, named[i] as usize, u32::MAX, to, from);\n"
        "        }",
        "FSR dispatch restore loop",
    )

    dlssfg = gpu / "dlssfg.rs"
    replace_once(
        dlssfg,
        "use windows::Win32::Graphics::Direct3D12::{\n"
        "    D3D12_COMMAND_LIST_TYPE_DIRECT, D3D12_FENCE_FLAG_NONE, D3D12_HEAP_FLAG_NONE, D3D12_HEAP_PROPERTIES,\n"
        "    D3D12_HEAP_TYPE_DEFAULT, D3D12_RESOURCE_DESC, D3D12_RESOURCE_DIMENSION_TEXTURE2D,\n",
        "use windows::Win32::Graphics::Direct3D12::{\n"
        "    D3D12_BOX, D3D12_COMMAND_LIST_TYPE_DIRECT, D3D12_FENCE_FLAG_NONE, D3D12_HEAP_FLAG_NONE, D3D12_HEAP_PROPERTIES,\n"
        "    D3D12_HEAP_TYPE_DEFAULT, D3D12_RESOURCE_DESC, D3D12_RESOURCE_DIMENSION_TEXTURE2D,\n"
        "    D3D12_TEXTURE_COPY_LOCATION, D3D12_TEXTURE_COPY_LOCATION_0, D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX,\n",
        "dlssfg imports",
    )
    replace_once(
        dlssfg,
        "struct InputCopies {\n"
        "    depth: ID3D12Resource,\n"
        "    vectors: ID3D12Resource,\n"
        "    made_for: [D3D12_RESOURCE_DESC; 2],\n"
        "    /// V2.8 (`BOGDY_FG_POOL_TRIM`): when the pair was last handed out (`crate::host::now_ms`).\n"
        "    used_ms: AtomicU64,\n"
        "}",
        "struct InputCopies {\n"
        "    depth: ID3D12Resource,\n"
        "    vectors: ID3D12Resource,\n"
        "    made_for: [D3D12_RESOURCE_DESC; 2],\n"
        "    /// The copied part of the motion vectors (render size, or display size with display-resolution vectors).\n"
        "    vectors_region: [u32; 2],\n"
        "    /// Whether that region is the whole source texture (a full `CopyResource`).\n"
        "    vectors_whole: bool,\n"
        "    /// V2.8 (`BOGDY_FG_POOL_TRIM`): when the pair was last handed out (`crate::host::now_ms`).\n"
        "    used_ms: AtomicU64,\n"
        "}",
        "InputCopies vector region",
    )
    replace_once(
        dlssfg,
        "/// Reuses idle copies of the same shape, or makes a pair in a free slot.\n"
        "/// If all six are held by lists or presents, this frame skips generation.\n"
        "fn input_copies(depth: &ID3D12Resource, vectors: &ID3D12Resource) -> Option<Arc<InputCopies>> {\n"
        "    let (depth_desc, depth_key) = describe(depth);\n"
        "    let (vectors_desc, vectors_key) = describe(vectors);\n"
        "    // As the title's, less what only its own use needs: a copy is written\n"
        "    // by copies and read by the feature.\n"
        "    let like = |mut desc: D3D12_RESOURCE_DESC| {\n"
        "        desc.Alignment = 0;\n"
        "        desc.Flags &= D3D12_RESOURCE_FLAG_ALLOW_DEPTH_STENCIL;\n"
        "        desc\n"
        "    };\n"
        "    let made_for = [like(depth_desc), like(vectors_desc)];\n"
        "    let mut pool = held(&COPIES);\n"
        "    let replace = match copy_slot(&pool, |copies| copies.made_for == made_for)? {\n"
        "        CopySlot::Reuse(index) => {\n"
        "            pool[index].used_ms.store(crate::host::now_ms(), Relaxed);\n"
        "            return Some(pool[index].clone());\n"
        "        }\n"
        "        CopySlot::Replace(index) => Some(index),\n"
        "        CopySlot::New => None,\n"
        "    };\n"
        "    let made = Arc::new(InputCopies {\n"
        "        depth: texture(&made_for[0], INPUT_REST)?,\n"
        "        vectors: texture(&made_for[1], INPUT_REST)?,\n"
        "        made_for,\n"
        "        used_ms: AtomicU64::new(crate::host::now_ms()),\n"
        "    });\n"
        "    COPIES_MADE.fetch_add(1, Relaxed);\n"
        "    tracing::debug!(\n"
        "        depth = format_args!(\"{}x{} format {}\", depth_key.0, depth_key.1, depth_key.2),\n"
        "        motion_vectors = format_args!(\"{}x{} format {}\", vectors_key.0, vectors_key.1, vectors_key.2),\n"
        "        \"frame generation: copies of the frame's depth and motion vectors made\"\n"
        "    );\n"
        "    if let Some(index) = replace {\n"
        "        pool[index] = made.clone();\n"
        "    } else {\n"
        "        pool.push(made.clone());\n"
        "    }\n"
        "    Some(made)\n"
        "}",
        "/// Reuses idle copies of the same shape, or makes a pair in a free slot.\n"
        "/// If all twelve are held by lists or presents, this frame skips generation.\n"
        "/// The motion-vector copy is made at the size the runtime reads (never\n"
        "/// larger than the source texture), as the FSR 4.1.2 #218 guard asks; the\n"
        "/// depth copy keeps the source size (D3D12 depth copies are whole-subresource)\n"
        "/// and is described to the runtime at the render size (`crate::fsrfg`).\n"
        "fn input_copies(depth: &ID3D12Resource, vectors: &ID3D12Resource, vectors_wanted: [u32; 2]) -> Option<Arc<InputCopies>> {\n"
        "    let (depth_desc, depth_key) = describe(depth);\n"
        "    let (vectors_desc, vectors_key) = describe(vectors);\n"
        "    let source_vectors = [vectors_desc.Width.min(u32::MAX as u64) as u32, vectors_desc.Height];\n"
        "    let vectors_region = crate::fsr_rdna2::copy_region(source_vectors, vectors_wanted);\n"
        "    if vectors_region[0] == 0 || vectors_region[1] == 0 {\n"
        "        return None;\n"
        "    }\n"
        "    let vectors_whole = crate::fsr_rdna2::whole_source(source_vectors, vectors_region);\n"
        "    // As the title's, less what only its own use needs: a copy is written\n"
        "    // by copies and read by the feature. The motion vectors copy is the\n"
        "    // frame's part only (render size, or the upscale size with display-size\n"
        "    // motion vectors), so it is smaller when the title's texture is larger.\n"
        "    let like = |mut desc: D3D12_RESOURCE_DESC| {\n"
        "        desc.Alignment = 0;\n"
        "        desc.Flags &= D3D12_RESOURCE_FLAG_ALLOW_DEPTH_STENCIL;\n"
        "        desc\n"
        "    };\n"
        "    let mut vectors_small = vectors_desc;\n"
        "    vectors_small.Width = u64::from(vectors_region[0]);\n"
        "    vectors_small.Height = vectors_region[1];\n"
        "    let made_for = [like(depth_desc), like(vectors_small)];\n"
        "    let mut pool = held(&COPIES);\n"
        "    let replace = match copy_slot(&pool, |copies| copies.made_for == made_for)? {\n"
        "        CopySlot::Reuse(index) => {\n"
        "            pool[index].used_ms.store(crate::host::now_ms(), Relaxed);\n"
        "            return Some(pool[index].clone());\n"
        "        }\n"
        "        CopySlot::Replace(index) => Some(index),\n"
        "        CopySlot::New => None,\n"
        "    };\n"
        "    let made = Arc::new(InputCopies {\n"
        "        depth: texture(&made_for[0], INPUT_REST)?,\n"
        "        vectors: texture(&made_for[1], INPUT_REST)?,\n"
        "        made_for,\n"
        "        vectors_region,\n"
        "        vectors_whole,\n"
        "        used_ms: AtomicU64::new(crate::host::now_ms()),\n"
        "    });\n"
        "    COPIES_MADE.fetch_add(1, Relaxed);\n"
        "    tracing::debug!(\n"
        "        depth = format_args!(\"{}x{} format {}\", depth_key.0, depth_key.1, depth_key.2),\n"
        "        motion_vectors = format_args!(\"{}x{} format {}\", vectors_key.0, vectors_key.1, vectors_key.2),\n"
        "        copied_motion_vectors = format_args!(\"{}x{}\", vectors_region[0], vectors_region[1]),\n"
        "        \"frame generation: copies of the frame's depth and motion vectors made\"\n"
        "    );\n"
        "    if let Some(index) = replace {\n"
        "        pool[index] = made.clone();\n"
        "    } else {\n"
        "        pool.push(made.clone());\n"
        "    }\n"
        "    Some(made)\n"
        "}",
        "input copy sizing",
    )
    replace_once(
        dlssfg,
        "    let Some(copies) = input_copies(depth, vectors) else {\n"
        "        missed_upscale(Some(title_list));\n"
        "        return;\n"
        "    };\n"
        "    const COPY_SOURCE: u32 = 0x800;\n"
        "    crate::list::uses(list, d.depth, COPY_SOURCE);\n"
        "    crate::list::uses(list, d.vectors, COPY_SOURCE);\n"
        "    // SAFETY: an open host list; the title's two textures in the layouts\n"
        "    // it hands them to its upscaler in, which shaders read and so a copy\n"
        "    // may (`crate::barriers`); our two, which every list leaves in their\n"
        "    // state of rest.\n"
        "    unsafe {\n"
        "        list.list.ResourceBarrier(&[\n"
        "            transition(&copies.depth, INPUT_REST, D3D12_RESOURCE_STATE_COPY_DEST),\n"
        "            transition(&copies.vectors, INPUT_REST, D3D12_RESOURCE_STATE_COPY_DEST),\n"
        "        ]);\n"
        "        list.list.CopyResource(&copies.depth, depth);\n"
        "        list.list.CopyResource(&copies.vectors, vectors);\n"
        "        list.list.ResourceBarrier(&[\n"
        "            transition(&copies.depth, D3D12_RESOURCE_STATE_COPY_DEST, INPUT_REST),\n"
        "            transition(&copies.vectors, D3D12_RESOURCE_STATE_COPY_DEST, INPUT_REST),\n"
        "        ]);\n"
        "    }",
        "    let vectors_size = crate::fsr_rdna2::vectors_size(d.render, d.upscale, d.vectors_at_output);\n"
        "    let Some(copies) = input_copies(depth, vectors, vectors_size) else {\n"
        "        missed_upscale(Some(title_list));\n"
        "        return;\n"
        "    };\n"
        "    const COPY_SOURCE: u32 = 0x800;\n"
        "    crate::list::uses(list, d.depth, COPY_SOURCE);\n"
        "    crate::list::uses(list, d.vectors, COPY_SOURCE);\n"
        "    // SAFETY: an open host list; the title's two textures in the layouts\n"
        "    // it hands them to its upscaler in, which shaders read and so a copy\n"
        "    // may (`crate::barriers`); our two, which every list leaves in their\n"
        "    // state of rest.\n"
        "    unsafe {\n"
        "        list.list.ResourceBarrier(&[\n"
        "            transition(&copies.depth, INPUT_REST, D3D12_RESOURCE_STATE_COPY_DEST),\n"
        "            transition(&copies.vectors, INPUT_REST, D3D12_RESOURCE_STATE_COPY_DEST),\n"
        "        ]);\n"
        "        list.list.CopyResource(&copies.depth, depth);\n"
        "        if copies.vectors_whole {\n"
        "            list.list.CopyResource(&copies.vectors, vectors);\n"
        "        } else {\n"
        "            let region = copies.vectors_region;\n"
        "            let src_box = D3D12_BOX { left: 0, top: 0, front: 0, right: region[0], bottom: region[1], back: 1 };\n"
        "            let location = |texture: &ID3D12Resource| D3D12_TEXTURE_COPY_LOCATION {\n"
        "                // SAFETY: a borrowed pointer the location never releases.\n"
        "                pResource: unsafe { std::mem::transmute_copy(texture) },\n"
        "                Type: D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX,\n"
        "                Anonymous: D3D12_TEXTURE_COPY_LOCATION_0 { SubresourceIndex: 0 },\n"
        "            };\n"
        "            list.list.CopyTextureRegion(\n"
        "                &location(&copies.vectors),\n"
        "                0,\n"
        "                0,\n"
        "                0,\n"
        "                &location(vectors),\n"
        "                Some(&src_box),\n"
        "            );\n"
        "        }\n"
        "        list.list.ResourceBarrier(&[\n"
        "            transition(&copies.depth, D3D12_RESOURCE_STATE_COPY_DEST, INPUT_REST),\n"
        "            transition(&copies.vectors, D3D12_RESOURCE_STATE_COPY_DEST, INPUT_REST),\n"
        "        ]);\n"
        "    }",
        "dispatched region copy",
    )
    replace_once(
        dlssfg,
        "        copies,\n"
        "        render: d.render,\n"
        "        vectors_size: if d.vectors_at_output { d.upscale } else { d.render },\n",
        "        copies,\n"
        "        render: d.render,\n"
        "        vectors_size,\n",
        "Inputs vectors_size",
    )
    replace_once(
        dlssfg,
        "fn pool_trim() -> bool {\n"
        "    static ON: OnceLock<bool> = OnceLock::new();\n"
        "    *ON.get_or_init(|| {\n"
        "        let on = bogdy_core::switches::var(\"BOGDY_FG_POOL_TRIM\").is_some_and(|v| matches!(v.trim(), \"1\" | \"on\" | \"true\" | \"yes\"));\n"
        "        if on {\n"
        "            tracing::info!(\n"
        "                \"frame generation: idle input copies and colour-without-interface textures are let go (BOGDY_FG_POOL_TRIM=1)\"\n"
        "            );\n"
        "        }\n"
        "        on\n"
        "    })\n"
        "}",
        "fn pool_trim() -> bool {\n"
        "    static ON: OnceLock<bool> = OnceLock::new();\n"
        "    *ON.get_or_init(|| {\n"
        "        let value = bogdy_core::switches::var(crate::fsr_rdna2::POOL_TRIM_VAR);\n"
        "        let on = crate::fsr_rdna2::pool_trim_enabled(value.as_deref(), crate::vendor::is_amd());\n"
        "        if on {\n"
        "            tracing::info!(\n"
        "                value = value.as_deref().unwrap_or(\"default\"),\n"
        "                \"frame generation: idle input copies and colour-without-interface textures are let go (BOGDY_FG_POOL_TRIM; on by default on AMD)\"\n"
        "            );\n"
        "        }\n"
        "        on\n"
        "    })\n"
        "}",
        "pool trim default",
    )
    replace_once(
        dlssfg,
        "        version = %context.provider,\n"
        "        card_memory_mb = context.memory / (1 << 20),\n"
        "        \"FSR frame generation: context made\"",
        "        version = %context.provider,\n"
        "        path = crate::fsr_rdna2::fg_path(&context.provider).label(),\n"
        "        card_memory_mb = context.memory / (1 << 20),\n"
        "        \"FSR frame generation: context made\"",
        "provider path log",
    )
    replace_once(
        dlssfg,
        "    let reset = p.anew || inputs.reset || p.earlier.is_none() || fresh_proxy;",
        "    let fresh_feature = p.feature.as_ref().is_none_or(|f| f.made_for != wanted);\n"
        "    let reset = p.anew || inputs.reset || p.earlier.is_none() || fresh_proxy || fresh_feature;",
        "reset on a new frame generation context",
    )
    replace_once(
        dlssfg,
        "        let copies = inputs.copies.clone();\n"
        "        let (render, jitter, vectors_scale, planes, fov) =\n"
        "            (inputs.render, inputs.jitter, inputs.vectors_scale, inputs.planes, inputs.fov);",
        "        let copies = inputs.copies.clone();\n"
        "        let (render, vectors_size, jitter, vectors_scale, planes, fov) = (\n"
        "            inputs.render,\n"
        "            inputs.vectors_size,\n"
        "            inputs.jitter,\n"
        "            inputs.vectors_scale,\n"
        "            inputs.planes,\n"
        "            inputs.fov,\n"
        "        );",
        "worker frame vectors_size",
    )
    replace_once(
        dlssfg,
        "                            size: display,\n"
        "                            rect,\n"
        "                            format,\n"
        "                            render,\n"
        "                            jitter,\n"
        "                            vectors_scale,",
        "                            size: display,\n"
        "                            rect,\n"
        "                            format,\n"
        "                            render,\n"
        "                            vectors_size,\n"
        "                            jitter,\n"
        "                            vectors_scale,",
        "worker Frame vectors_size",
    )
    replace_once(
        dlssfg,
        "                    size: display,\n"
        "                    rect,\n"
        "                    format,\n"
        "                    render: inputs.render,\n"
        "                    jitter: inputs.jitter,",
        "                    size: display,\n"
        "                    rect,\n"
        "                    format,\n"
        "                    render: inputs.render,\n"
        "                    vectors_size: inputs.vectors_size,\n"
        "                    jitter: inputs.jitter,",
        "present Frame vectors_size",
    )

    fsrfg = gpu / "fsrfg.rs"
    replace_once(
        fsrfg,
        "    pub render: [u32; 2],\n"
        "    /// As the title gives them to its upscaler: jitter in render pixels,",
        "    pub render: [u32; 2],\n"
        "    /// The size of the motion vectors the frame uses: render size, or the\n"
        "    /// display/upscale size with display-resolution motion vectors.\n"
        "    pub vectors_size: [u32; 2],\n"
        "    /// As the title gives them to its upscaler: jitter in render pixels,",
        "Frame vectors_size field",
    )
    replace_once(
        fsrfg,
        "    if !fits(render, depth) || !fits(render, vectors) {\n"
        "        return Some(format!(\n"
        "            \"inputs of {} in a depth texture of {} and a motion vector texture of {}\",\n"
        "            text(render),\n"
        "            text(depth),\n"
        "            text(vectors)\n"
        "        ));\n"
        "    }\n"
        "    None\n"
        "}\n"
        "\n"
        "/// V3.0 C: how many of the extra outputs of sizes `extra` are given to a",
        "    if !fits(render, depth) || !fits(render, vectors) {\n"
        "        return Some(format!(\n"
        "            \"inputs of {} in a depth texture of {} and a motion vector texture of {}\",\n"
        "            text(render),\n"
        "            text(depth),\n"
        "            text(vectors)\n"
        "        ));\n"
        "    }\n"
        "    None\n"
        "}\n"
        "\n"
        "/// Why the motion-vector texture is not large enough for the frame's used\n"
        "/// region (`vectors_size`), if it is not.\n"
        "fn unfit_vectors(vectors_size: [u32; 2], vectors: [u32; 2]) -> Option<String> {\n"
        "    let ok = vectors_size[0] != 0\n"
        "        && vectors_size[1] != 0\n"
        "        && vectors_size[0] <= vectors[0]\n"
        "        && vectors_size[1] <= vectors[1];\n"
        "    (!ok).then(|| {\n"
        "        format!(\n"
        "            \"motion vectors of {}x{} given for a frame of {}x{}\",\n"
        "            vectors[0], vectors[1], vectors_size[0], vectors_size[1]\n"
        "        )\n"
        "    })\n"
        "}\n"
        "\n"
        "/// V3.0 C: how many of the extra outputs of sizes `extra` are given to a",
        "unfit_vectors validation",
    )
    replace_once(
        fsrfg,
        "        if let Some(why) = unfit {\n"
        "            return Err(format!(\"the frame is not given to the context: {why}\"));\n"
        "        }\n"
        "        let frame = self.next.fetch_add(1, Relaxed);",
        "        if let Some(why) = unfit {\n"
        "            return Err(format!(\"the frame is not given to the context: {why}\"));\n"
        "        }\n"
        "        if let Some(why) = unfit_vectors(f.vectors_size, dims(f.vectors)) {\n"
        "            return Err(format!(\"the frame is not given to the context: {why}\"));\n"
        "        }\n"
        "        let frame = self.next.fetch_add(1, Relaxed);",
        "generate vector size validation",
    )
    replace_once(
        fsrfg,
        "        let prepare = Prepare {\n"
        "            header: Header::new(ffx::DISPATCH_FRAMEGENERATION_PREPARE_V2),\n"
        "            frame,\n"
        "            flags: own_flags,\n"
        "            list: list.as_raw(),\n"
        "            render: f.render,\n"
        "            jitter: f.jitter,\n"
        "            vectors_scale: f.vectors_scale.map(|v| if v == 0.0 { 1.0 } else { v }),\n"
        "            frame_ms: f.frame_ms,\n"
        "            reset: f.reset,\n"
        "            near: f.planes[0],\n"
        "            far: f.planes[1],\n"
        "            fov: f.fov,\n"
        "            // As AMD's sample: the runtime's own unit.\n"
        "            meters: 0.0,\n"
        "            depth: ffx::resource(f.depth, ffx::STATE_COMPUTE_READ),\n"
        "            vectors: ffx::resource(f.vectors, ffx::STATE_COMPUTE_READ),\n"
        "            position: f.position,\n"
        "            up: f.up,\n"
        "            right: f.right,\n"
        "            forward: f.forward,\n"
        "        };",
        "        // FSR 4.1.2 FidelityFX-SDK #218 guard, extended to frame generation:\n"
        "        // the runtime is told the size the frame uses (render size for depth\n"
        "        // and render-size vectors; display size for display-resolution\n"
        "        // vectors), even where our copy keeps a larger source dimension.\n"
        "        let sized = |texture: &ID3D12Resource, size: [u32; 2]| {\n"
        "            let mut resource = ffx::resource(texture, ffx::STATE_COMPUTE_READ);\n"
        "            if size[0] != 0 && size[1] != 0 {\n"
        "                resource.description.width = resource.description.width.min(size[0]);\n"
        "                resource.description.height = resource.description.height.min(size[1]);\n"
        "            }\n"
        "            resource\n"
        "        };\n"
        "        let prepare = Prepare {\n"
        "            header: Header::new(ffx::DISPATCH_FRAMEGENERATION_PREPARE_V2),\n"
        "            frame,\n"
        "            flags: own_flags,\n"
        "            list: list.as_raw(),\n"
        "            render: f.render,\n"
        "            jitter: f.jitter,\n"
        "            vectors_scale: f.vectors_scale.map(|v| if v == 0.0 { 1.0 } else { v }),\n"
        "            frame_ms: f.frame_ms,\n"
        "            reset: f.reset,\n"
        "            near: f.planes[0],\n"
        "            far: f.planes[1],\n"
        "            fov: f.fov,\n"
        "            // As AMD's sample: the runtime's own unit.\n"
        "            meters: 0.0,\n"
        "            depth: sized(f.depth, f.render),\n"
        "            vectors: sized(f.vectors, f.vectors_size),\n"
        "            position: f.position,\n"
        "            up: f.up,\n"
        "            right: f.right,\n"
        "            forward: f.forward,\n"
        "        };",
        "fitted frame generation input descriptions",
    )
    replace_once(
        fsrfg,
        "        let provider = ffx::provider(&mut handle).unwrap_or_else(|| \"?\".to_owned());\n"
        "        let mut usage = MemoryUsage::default();",
        "        let provider = ffx::provider(&mut handle).unwrap_or_else(|| \"?\".to_owned());\n"
        "        tracing::info!(\n"
        "            provider = %provider,\n"
        "            path = crate::fsr_rdna2::fg_path(&provider).label(),\n"
        "            \"FSR frame generation: runtime provider selected\"\n"
        "        );\n"
        "        let mut usage = MemoryUsage::default();",
        "provider path log",
    )
    replace_once(
        fsrfg,
        "        // A depth or motion vector texture smaller than the part used.\n"
        "        assert!(unfit_frame(size, render, size, render, [1280, 720], render, size, size).is_some());\n"
        "        assert!(unfit_frame(size, render, size, render, render, [1712, 720], size, size).is_some());\n"
        "    }\n"
        "}",
        "        // A depth or motion vector texture smaller than the part used.\n"
        "        assert!(unfit_frame(size, render, size, render, [1280, 720], render, size, size).is_some());\n"
        "        assert!(unfit_frame(size, render, size, render, render, [1712, 720], size, size).is_some());\n"
        "    }\n"
        "\n"
        "    #[test]\n"
        "    fn motion_vectors_must_cover_the_region_the_frame_uses() {\n"
        "        use super::unfit_vectors;\n"
        "        assert_eq!(unfit_vectors([1920, 1080], [1920, 1080]), None);\n"
        "        assert_eq!(unfit_vectors([1920, 1080], [2560, 1440]), None);\n"
        "        assert!(unfit_vectors([2560, 1440], [1920, 1080]).is_some());\n"
        "        assert!(unfit_vectors([0, 1080], [1920, 1080]).is_some());\n"
        "    }\n"
        "}",
        "vector size test",
    )


if __name__ == "__main__":
    main()
