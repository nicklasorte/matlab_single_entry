classdef test_seadlib_error_level_rev1 < matlab.unittest.TestCase
    %TEST_SEADLIB_ERROR_LEVEL_REV1 SEADLib's error values become 9999 dB; real losses don't change.
    %   Run with: runtests('test_seadlib_error_level_rev1')

    methods (Test)
        function errors_become_9999(tc)
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(fileparts(fileparts(mfilename("fullpath"))), "src")));
            % rows: real, 1000 dB, 999 dB, Inf, NaN, mode 999, mode 333, a real loss over 1000 dB
            L = [150 160; 1000 170; 180 999; Inf 190; 190 NaN; 200 210; 200 210; 1016.6 1001];
            m = [0; 5; 5; 10; 10; 999; 333; 10];
            want = [150 160; 9999 170; 180 9999; 9999 190; 190 9999; 9999 9999; 9999 9999; 1016.6 1001];
            tc.verifyEqual(seadlib_error_level_rev1(L, m), want);
        end
    end
end
