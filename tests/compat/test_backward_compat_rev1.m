classdef test_backward_compat_rev1 < matlab.unittest.TestCase
    %TEST_BACKWARD_COMPAT_REV1 The code gives the frozen results, to the last bit.
    %   Set SINGLE_ENTRY_BASELINE to the folder that
    %   make_backward_compat_baseline_rev1 made. Its hash, commit, release, and
    %   computer are in baseline_rev1.csv. Without that folder, or on another
    %   release or computer, the tests are filtered: that isn't a pass.
    %   DRAFT//PRE-DECISIONAL.

    properties
        Folder
        Old
    end

    methods (TestClassSetup)
        function setup(tc)
            here = string(fileparts(mfilename("fullpath")));
            was = path;
            tc.addTeardown(@path, was);
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(here));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(fileparts(fileparts(here)), "ras")));
            setup_ras_rev1();
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture(["itm:validity:Distance", "itm:validity:Caution"]));
            tc.Folder = string(getenv("SINGLE_ENTRY_BASELINE"));
            file = fullfile(tc.Folder, "baseline.mat");
            tc.assumeTrue(tc.Folder ~= "" && isfile(file), "Set SINGLE_ENTRY_BASELINE.");
            want = readtable(fullfile(here, "baseline_rev1.csv"), TextType="string", Delimiter=",");
            tc.assertEqual(file_sha256_rev1(file), want.sha256, "This isn't the baseline in baseline_rev1.csv.");
            tc.assumeEqual(string(version), want.release, "The baseline is from another MATLAB release.");
            tc.assumeEqual(string(computer("arch")), want.computer, "The baseline is from another kind of computer.");
            tc.Old = load(file, "results").results;
        end
    end

    methods
        function same(tc, new)
            d = backward_compat_diff_rev1(tc.Old, new);
            tc.verifyEmpty(d, strjoin(d(1:min(end, 30)), newline));
        end
    end

    methods (Test)
        function a_new_run_gives_the_same_numbers(tc)
            tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            tc.same(backward_compat_run_rev1(fullfile(tmp, "new")));
        end

        function an_old_rev_folder_gives_the_same_numbers(tc)
            % The old code's Rev folders, opened by this code
            tmp = fullfile(string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder), "old");
            mkdir(tmp);
            for name = ["Rev1", "Rev2", "ras.xlsx"]
                copyfile(fullfile(tc.Folder, name), fullfile(tmp, name));
            end
            tc.same(backward_compat_run_rev1(tmp));
        end

        function the_cases_are_worth_freezing(tc)
            % Most sites have a zone that is neither empty nor every point,
            % and no two patterns give the same required path loss
            r = tc.Old.Rev1;
            part = 0;
            need = {};
            for label = setdiff(string(fieldnames(r)), "summary", "stable").'
                z = r.(label).(label + "_ITM_1_zones").zones;
                n = size(r.(label).(label + "_sim_array_list_bs").sim_array_list_bs, 1);
                part = part + any(z.n_kept > 0 & z.n_kept < n);
                need{end + 1} = r.(label).(label + "_azi_required_pathloss").azi_required_pathloss(:, 2); %#ok<AGROW>
            end
            tc.verifyGreaterThanOrEqual(part, numel(need) - 1)              % one site has no grid;
            for k = 5:11                                    % f1245 through two_satellites
                for m = k + 1:11
                    tc.verifyFalse(isequal(need{k}, need{m}), "patterns " + k + " and " + m);
                end
            end
        end

        function one_bit_is_a_difference(tc)
            new = tc.Old;
            x = new.Rev1.flat.ITM_pathloss_1_1_flat.pathloss;
            x(3, 2) = x(3, 2) + eps(x(3, 2));
            new.Rev1.flat.ITM_pathloss_1_1_flat.pathloss = x;
            new.Rev2 = rmfield(new.Rev2, "K1");
            tc.verifyNumElements(backward_compat_diff_rev1(tc.Old, new), 2);
        end
    end
end
