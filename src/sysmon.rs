//! Host system metrics (CPU load, CPU clock, memory) for the monitoring UI.
//!
//! Uses only the Windows API surface already linked by the MSVC toolchain
//! (kernel32) plus PDH for the current processor frequency. Everything is
//! best-effort: a failed counter simply yields `0.0`, which the UI renders as
//! an unavailable value.

use std::ffi::c_void;

#[repr(C)]
struct FileTime {
    low: u32,
    high: u32,
}

impl FileTime {
    fn as_u64(self) -> u64 {
        ((self.high as u64) << 32) | self.low as u64
    }
}

#[repr(C)]
struct MemoryStatusEx {
    dw_length: u32,
    dw_memory_load: u32,
    ull_total_phys: u64,
    ull_avail_phys: u64,
    ull_total_page_file: u64,
    ull_avail_page_file: u64,
    ull_total_virtual: u64,
    ull_avail_virtual: u64,
    ull_avail_extended_virtual: u64,
}

type PdhHQuery = isize;
type PdhHCounter = isize;

const PDH_FMT_DOUBLE: u32 = 0x0000_0200;
const ALL_PROCESSOR_GROUPS: u32 = 0xFFFF;

#[repr(C)]
union PdhFmtCounterValue {
    _long: i32,
    double_value: f64,
    _large: i64,
    _ansi: *const u8,
    _wide: *const u16,
}

#[link(name = "kernel32")]
extern "system" {
    fn GetSystemTimes(
        idle: *mut FileTime,
        kernel: *mut FileTime,
        user: *mut FileTime,
    ) -> i32;
    fn GlobalMemoryStatusEx(buffer: *mut MemoryStatusEx) -> i32;
    fn GetActiveProcessorCount(groups: u32) -> u32;
}

#[link(name = "pdh")]
extern "system" {
    fn PdhOpenQueryW(
        data_source: *const u16,
        user_data: usize,
        query: *mut PdhHQuery,
    ) -> u32;
    fn PdhAddCounterW(
        query: PdhHQuery,
        counter_path: *const u16,
        user_data: usize,
        counter: *mut PdhHCounter,
    ) -> u32;
    fn PdhCollectQueryData(query: PdhHQuery) -> u32;
    fn PdhGetFormattedCounterValue(
        counter: PdhHCounter,
        format: u32,
        counter_type: *mut u32,
        value: *mut PdhFmtCounterValue,
    ) -> u32;
    fn PdhCloseQuery(query: PdhHQuery);
}

fn to_wide(value: &str) -> Vec<u16> {
    value.encode_utf16().chain(std::iter::once(0)).collect()
}

/// A single sample of host metrics. `cpu_mhz` and the memory fields are `0.0`
/// when the corresponding source is unavailable.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct SysMetrics {
    pub cpu_load: f64,
    pub cpu_mhz: f64,
    pub cpu_count: u32,
    pub mem_used_mb: f64,
    pub mem_total_mb: f64,
    pub mem_percent: f64,
}

pub struct SysMon {
    previous: Option<(u64, u64)>,
    cpu_count: u32,
    pdh: Option<(PdhHQuery, PdhHCounter)>,
}

impl SysMon {
    pub fn new() -> Self {
        let cpu_count = unsafe { GetActiveProcessorCount(ALL_PROCESSOR_GROUPS) };
        SysMon {
            previous: None,
            cpu_count,
            pdh: None,
        }
    }

    fn ensure_pdh(&mut self) {
        if self.pdh.is_some() {
            return;
        }
        let mut query: PdhHQuery = 0;
        let path = to_wide(r"\Processor Information(_Total)\Processor Frequency");
        let status = unsafe { PdhOpenQueryW(std::ptr::null(), 0, &mut query) };
        if status != 0 {
            return;
        }
        let mut counter: PdhHCounter = 0;
        let status = unsafe { PdhAddCounterW(query, path.as_ptr(), 0, &mut counter) };
        if status != 0 {
            unsafe { PdhCloseQuery(query) };
            return;
        }
        self.pdh = Some((query, counter));
    }

    fn cpu_frequency(&mut self) -> f64 {
        self.ensure_pdh();
        let Some((query, counter)) = self.pdh else {
            return 0.0;
        };
        let mut value = PdhFmtCounterValue { _long: 0 };
        let mut counter_type: u32 = 0;
        let status = unsafe {
            PdhCollectQueryData(query);
            PdhGetFormattedCounterValue(
                counter,
                PDH_FMT_DOUBLE,
                &mut counter_type,
                &mut value,
            )
        };
        if status != 0 {
            return 0.0;
        }
        let mhz = unsafe { value.double_value };
        if mhz.is_finite() && mhz > 0.0 {
            mhz
        } else {
            0.0
        }
    }

    pub fn sample(&mut self) -> SysMetrics {
        let mut idle = FileTime { low: 0, high: 0 };
        let mut kernel = FileTime { low: 0, high: 0 };
        let mut user = FileTime { low: 0, high: 0 };
        let mut cpu_load = 0.0;
        if unsafe { GetSystemTimes(&mut idle, &mut kernel, &mut user) } != 0 {
            let idle = idle.as_u64();
            let total = kernel.as_u64().saturating_add(user.as_u64());
            if let Some((prev_idle, prev_total)) = self.previous {
                let d_total = total.saturating_sub(prev_total);
                let d_idle = idle.saturating_sub(prev_idle);
                if d_total > 0 {
                    cpu_load = (1.0 - d_idle as f64 / d_total as f64) * 100.0;
                    cpu_load = cpu_load.clamp(0.0, 100.0);
                }
            }
            self.previous = Some((idle, total));
        }

        let mut mem_used_mb = 0.0;
        let mut mem_total_mb = 0.0;
        let mut mem_percent = 0.0;
        let mut status = MemoryStatusEx {
            dw_length: 0,
            dw_memory_load: 0,
            ull_total_phys: 0,
            ull_avail_phys: 0,
            ull_total_page_file: 0,
            ull_avail_page_file: 0,
            ull_total_virtual: 0,
            ull_avail_virtual: 0,
            ull_avail_extended_virtual: 0,
        };
        status.dw_length = std::mem::size_of::<MemoryStatusEx>() as u32;
        if unsafe { GlobalMemoryStatusEx(&mut status) } != 0 {
            mem_total_mb = status.ull_total_phys as f64 / (1024.0 * 1024.0);
            mem_used_mb = mem_total_mb - status.ull_avail_phys as f64 / (1024.0 * 1024.0);
            mem_percent = if mem_total_mb > 0.0 {
                (mem_used_mb / mem_total_mb * 100.0).clamp(0.0, 100.0)
            } else {
                0.0
            };
        }

        SysMetrics {
            cpu_load,
            cpu_mhz: self.cpu_frequency(),
            cpu_count: self.cpu_count,
            mem_used_mb,
            mem_total_mb,
            mem_percent,
        }
    }
}

impl Default for SysMon {
    fn default() -> Self {
        Self::new()
    }
}

impl Drop for SysMon {
    fn drop(&mut self) {
        if let Some((query, _)) = self.pdh.take() {
            unsafe { PdhCloseQuery(query) };
        }
    }
}

// Keep the FFI crate free of unused warnings for the void pointer import on
// non-Windows hosts; the module is only meaningful on Windows.
#[allow(dead_code)]
fn _assert_c_void(_: *const c_void) {}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn metrics_are_finite_and_memory_is_known() {
        let mut mon = SysMon::new();
        let first = mon.sample();
        let second = mon.sample();
        assert!(first.cpu_load.is_finite() && (0.0..=100.0).contains(&first.cpu_load));
        assert!(second.cpu_load.is_finite() && (0.0..=100.0).contains(&second.cpu_load));
        assert!(second.mem_total_mb > 0.0, "total memory should be reported");
        assert!(second.mem_used_mb.is_finite() && second.mem_used_mb >= 0.0);
        assert!(second.cpu_mhz.is_finite() && second.cpu_mhz >= 0.0);
        assert!(second.cpu_count >= 1);
        assert!(
            second.cpu_mhz > 0.0,
            "current processor frequency should be reported by PDH"
        );
    }
}