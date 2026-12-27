use shadow_bridge::{RawHighlightRecoveryIntent, RawPipelinePath, RawPipelineReceipt};
use shadow_domain::{
    PhotoFoundationNode, RawFoundationDenoise, RawFoundationDenoiseModel, RawTemperatureTint,
    RawWhiteBalance, RecipeInputSettings, RecipeOpticsSettings, RecipeSnapshot,
};

use super::*;

fn manual_white_balance() -> RawWhiteBalance {
    RawWhiteBalance::temperature_tint(
        RawTemperatureTint::new(6_400, 12).expect("manual temperature/tint"),
    )
}

fn resolved_with_white_balance(white_balance: RawWhiteBalance) -> ResolvedFoundationDevelopment {
    let snapshot = RecipeSnapshot::new_with_input_settings(
        1,
        RecipeInputSettings::default().with_raw_white_balance(white_balance),
        Vec::new(),
    )
    .expect("build Foundation with absolute white balance");
    ResolvedFoundationDevelopment::from_snapshot(&snapshot)
}

fn receipt(
    path: RawPipelinePath,
    requested_plan: RawDevelopmentPlan,
    effective_plan: RawDevelopmentPlan,
) -> RawPipelineReceipt {
    RawPipelineReceipt {
        schema_version: RawPipelineReceipt::CURRENT_SCHEMA_VERSION,
        path,
        cache_identity: "raw-cache-fixture".to_owned(),
        pipeline_identity: "raw-pipeline-fixture".to_owned(),
        requested_plan,
        effective_plan,
        ..RawPipelineReceipt::default()
    }
}

#[test]
fn every_render_intent_binds_the_same_foundation_white_balance() {
    let white_balance = manual_white_balance();

    let resolved = resolved_with_white_balance(white_balance);
    for plan in [
        resolved.preview_plan(),
        resolved.detail_plan(),
        resolved.export_plan(),
    ] {
        assert_eq!(plan.white_balance, white_balance);
    }
}

#[test]
fn resolved_contract_keeps_foundation_bypass_and_ai_visibility_independent() {
    let optics = RecipeOpticsSettings::new(true, false, true, false, false)
        .with_manual_corrections(8, -3, 5, -11, 63)
        .with_manual_profile("camera", "model", "lens", "profile");
    let ai =
        RawFoundationDenoise::enabled(RawFoundationDenoiseModel::RawNindPublicBayerRelease5_6_0);
    let foundation = PhotoFoundationNode::new(
        RecipeInputSettings::new(optics)
            .with_enabled(false)
            .with_raw_white_balance(manual_white_balance())
            .with_raw_ai_denoise(ai),
    );
    let snapshot = RecipeSnapshot::new_with_foundation(1, foundation, Vec::new())
        .expect("build Foundation source contract");

    let resolved = ResolvedFoundationDevelopment::from_snapshot(&snapshot);
    assert_eq!(
        resolved.preview_plan().white_balance,
        RawWhiteBalance::AsShot
    );
    assert!(!resolved.optics().enabled);
    assert!(!resolved.optics().correct_distortion);
    assert_eq!(resolved.optics().manual_vignetting_midpoint, 63);
    assert_eq!(resolved.optics().lens_profile_model, "profile");
    assert!(resolved.raw_ai_denoise().is_effective());
    assert_eq!(
        resolved.preview_plan().white_balance,
        resolved.detail_plan().white_balance
    );
    assert_eq!(
        resolved.detail_plan().white_balance,
        resolved.export_plan().white_balance
    );
}

#[test]
fn manual_white_balance_requires_an_exact_raw_frame_receipt() {
    let requested = resolved_with_white_balance(manual_white_balance()).preview_plan();
    let exact = receipt(RawPipelinePath::ShadowRawFrame, requested, requested);
    ensure_foundation_development_receipt(requested, &exact)
        .expect("exact RawFrame development receipt");

    let decoded = receipt(RawPipelinePath::DecodedRaster, requested, requested);
    let error = ensure_foundation_development_receipt(requested, &decoded)
        .expect_err("decoded RGB cannot execute manual sensor white balance");
    assert!(error.to_string().contains("sensor-domain RawFrame"));

    let as_shot_effective = resolved_with_white_balance(RawWhiteBalance::AsShot).preview_plan();
    let changed = receipt(
        RawPipelinePath::ShadowRawFrame,
        requested,
        as_shot_effective,
    );
    assert!(
        ensure_foundation_development_receipt(requested, &changed).is_err(),
        "negotiation may not discard the requested absolute white balance"
    );
}

#[test]
fn manual_white_balance_rejects_rgb_isolation_while_as_shot_allows_it() {
    let manual = resolved_with_white_balance(manual_white_balance()).preview_plan();
    assert!(ensure_foundation_allows_rgb_fallback(manual).is_err());
    let as_shot = resolved_with_white_balance(RawWhiteBalance::AsShot).preview_plan();
    assert!(ensure_foundation_allows_rgb_fallback(as_shot).is_ok());
}

#[test]
fn clipped_highlight_continuity_is_the_default_source_contract() {
    for historical_switch in [false, true] {
        let snapshot = RecipeSnapshot::new_with_input_settings(
            1,
            RecipeInputSettings::default().with_raw_highlight_repair_enabled(historical_switch),
            Vec::new(),
        )
        .expect("build default highlight-continuity Foundation");
        let resolved = ResolvedFoundationDevelopment::from_snapshot(&snapshot);
        for plan in [
            resolved.preview_plan(),
            resolved.detail_plan(),
            resolved.export_plan(),
        ] {
            assert_eq!(
                plan.highlight_recovery,
                RawHighlightRecoveryIntent::ProviderDefault
            );
            ensure_foundation_development_receipt(
                plan,
                &receipt(RawPipelinePath::ShadowRawFrame, plan, plan),
            )
            .expect("RawFrame executes the default clipped-highlight source contract");
            ensure_foundation_development_receipt(
                plan,
                &receipt(RawPipelinePath::DecodedRaster, plan, plan),
            )
            .expect("ordinary RGB remains a legal no-sensor-evidence fallback");
            ensure_foundation_allows_rgb_fallback(plan)
                .expect("default continuity does not make non-RAW photos unavailable");
        }
    }
}
