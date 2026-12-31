function workers = p2p_worker_count_rev1(requested, opts)
%P2P_WORKER_COUNT_REV1 Number of pool workers: at least 2 GB of RAM each, no more than the cores.
%   workers = P2P_WORKER_COUNT_REV1(requested) returns
%     min(requested, numcores, floor(floor(total_bytes/1.06e9)/2))
%   and at least 1. This is Nick's check_parallel_toolbox rule
%   (matlab_single_entry/lib, generic_bugsplat): "min([RAM/2GB or
%   max_cores])", with 1.06e9 bytes per GB as there, plus a cap at the
%   number asked for.
%
%   check_parallel_toolbox reads RAM with memory, which exists only on
%   Windows ("Function MEMORY is not available on this platform" on the
%   Mac, R2025b). This reads it from Java instead
%   (OperatingSystemMXBean.getTotalPhysicalMemorySize), on every platform.
%
%   Name-value options, for tests: cores (default feature("numcores")),
%   ram_bytes (default the machine's physical RAM).
%
%   Built-ins: feature("numcores"), java.lang.management.ManagementFactory.

arguments
    requested (1, 1) double {mustBePositive, mustBeInteger}
    opts.cores (1, 1) double {mustBePositive, mustBeInteger} = feature("numcores")
    opts.ram_bytes (1, 1) double {mustBePositive} = physical_ram_bytes()
end
ram_workers = floor(floor(opts.ram_bytes/1.06e9)/2);
workers = max(1, min([requested, opts.cores, ram_workers]));
end

function b = physical_ram_bytes()
% Installed memory (bytes)
b = double(java.lang.management.ManagementFactory.getOperatingSystemMXBean().getTotalPhysicalMemorySize());
end
