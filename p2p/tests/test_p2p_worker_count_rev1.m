classdef test_p2p_worker_count_rev1 < matlab.unittest.TestCase
    %TEST_P2P_WORKER_COUNT_REV1 Worker count: at least 2 GB of RAM per worker, no more than the cores.
    %   Nick's check_parallel_toolbox (matlab_single_entry, generic_bugsplat):
    %   workers = min(floor(floor(total_bytes/1.06e9)/2), numcores), capped
    %   here also by the number asked for, and never below 1.
    %   Run with: runtests('test_p2p_worker_count_rev1')

    methods (TestClassSetup)
        function paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end

    methods (Test)
        function memory_limits(tc)
            % 24 GiB = 25,769,803,776 bytes: floor(25769803776/1.06e9) = 24,
            % /2 = 12 workers by RAM; 16 cores; asked for 32 -> 12
            tc.verifyEqual(p2p_worker_count_rev1(32, cores=16, ram_bytes=25769803776), 12);
        end

        function cores_limit(tc)
            % same RAM (12 by RAM), 8 cores, asked for 32 -> 8
            tc.verifyEqual(p2p_worker_count_rev1(32, cores=8, ram_bytes=25769803776), 8);
        end

        function request_limits(tc)
            % asked for 4 with room for 8 -> 4
            tc.verifyEqual(p2p_worker_count_rev1(4, cores=8, ram_bytes=25769803776), 4);
        end

        function never_below_one(tc)
            % 3e9 bytes: floor(2.83) = 2 GB, /2 = 1; 1e9 bytes: 0 GB -> still 1
            tc.verifyEqual(p2p_worker_count_rev1(8, cores=8, ram_bytes=3e9), 1);
            tc.verifyEqual(p2p_worker_count_rev1(8, cores=8, ram_bytes=1e9), 1);
        end

        function live_machine(tc)
            % On this machine: between 1 and the core count, and no more
            % than one worker per 2 GB of the RAM Java reports
            n = p2p_worker_count_rev1(1000);
            bytes = double(java.lang.management.ManagementFactory.getOperatingSystemMXBean().getTotalPhysicalMemorySize());
            tc.verifyGreaterThanOrEqual(n, 1);
            tc.verifyLessThanOrEqual(n, feature("numcores"));
            tc.verifyLessThanOrEqual(n, max(1, floor(floor(bytes/1.06e9)/2)));
        end
    end
end
