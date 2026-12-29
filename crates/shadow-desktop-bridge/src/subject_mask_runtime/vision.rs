//! Apple Vision foreground labels in the same original coordinates as guided SAM.
//! Pick a single visible instance by area and proximity to the crop center.

use shadow_ai::{
    AdmittedModelIdentity, BackendKind, EXECUTION_ROUTE_IDENTITY_CONTRACT_VERSION,
    ExecutionRouteIdentity, NumericPrecision, ProviderExecutionClass, ProviderIdentity,
    RasterExtent, RunPlan,
};
use shadow_domain::PhotoGeometry;

use super::{SubjectMaskRuntimeError, geometry::visible_canvas_samples};

#[cxx::bridge(namespace = "shadow_vision")]
mod native {
    struct ForegroundLabels {
        width: u32,
        height: u32,
        labels: Vec<u8>,
        revision: u32,
        os_build: String,
    }

    unsafe extern "C++" {
        include!("subject_mask_runtime/vision.hpp");
        fn foreground_labels(jpeg: &[u8]) -> Result<ForegroundLabels>;
    }
}

#[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
pub(super) fn select_foreground(
    jpeg: &[u8],
    coordinate_extent: RasterExtent,
    geometry: PhotoGeometry,
) -> Result<(Vec<u8>, RasterExtent, ExecutionRouteIdentity, RunPlan), SubjectMaskRuntimeError> {
    let result = native::foreground_labels(jpeg)
        .map_err(|error| SubjectMaskRuntimeError::Vision(error.to_string()))?;
    if result.labels.is_empty() {
        return Err(SubjectMaskRuntimeError::SubjectNotFound);
    }
    let raster = RasterExtent::new(result.width, result.height)
        .map_err(|_| SubjectMaskRuntimeError::RuntimeMaskMalformed)?;
    let width = raster.width as usize;
    let height = raster.height as usize;
    if width.checked_mul(height) != Some(result.labels.len()) {
        return Err(SubjectMaskRuntimeError::RuntimeMaskMalformed);
    }
    let mut area = [0_u32; 256];
    let mut weights = [0.0_f64; 256];
    for (original, center_weight) in visible_canvas_samples(geometry, coordinate_extent) {
        let x = ((original.x.get() * width as f64) as usize).min(width - 1);
        let y = ((original.y.get() * height as f64) as usize).min(height - 1);
        let id = usize::from(result.labels[y * width + x]);
        area[id] += 1;
        weights[id] += center_weight;
    }
    let id = (1_u8..=255)
        .filter(|&id| area[usize::from(id)] >= 3)
        .max_by(|&a, &b| weights[usize::from(a)].total_cmp(&weights[usize::from(b)]))
        .ok_or(SubjectMaskRuntimeError::SubjectNotFound)?;
    let samples = result
        .labels
        .into_iter()
        .map(|label| if label == id { 255 } else { 0 })
        .collect();
    let route = ExecutionRouteIdentity {
        contract_version: EXECUTION_ROUTE_IDENTITY_CONTRACT_VERSION,
        provider: ProviderIdentity {
            provider_id: "apple.vision.foreground-instance".into(),
            adapter_revision: "visible-instance-gray8-v1".into(),
            execution_class: ProviderExecutionClass::SystemFramework,
        },
        model: AdmittedModelIdentity::SystemFramework {
            framework: "Vision".into(),
            request_name: "VNGenerateForegroundInstanceMaskRequest".into(),
            request_revision: result.revision,
            operating_system_build: result.os_build,
        },
    };
    // The framework owns device placement. The reported precision is the
    // admitted Gray8 output boundary, not a claim about Vision's model math.
    let plan = RunPlan {
        backend_id: "apple-vision/system-managed".into(),
        backend_kind: BackendKind::ExternalLocal,
        precision: NumericPrecision::Int8,
        cpu_threads: 1,
        reserved_system_ram_bytes: 0,
        reserved_device_memory_bytes: 0,
    };
    Ok((samples, raster, route, plan))
}
