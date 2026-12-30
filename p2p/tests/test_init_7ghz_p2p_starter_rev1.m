classdef test_init_7ghz_p2p_starter_rev1 < matlab.unittest.TestCase
    %TEST_INIT_7GHZ_P2P_STARTER_REV1 The starter script, init_7ghz_p2p_starter_rev1.
    %   The script downloads the runner. Here it gets an address that doesn't exist, so it
    %   falls back to the copy in its folder: a stand-in that saves the settings it's given.
    %   The real runner then has to take the same settings. Synthetic data only.
    %   Run with: runtests('test_init_7ghz_p2p_starter_rev1')

    properties
        Repo
        Tmp
    end

    methods (TestMethodSetup)
        function setup(tc)
            tc.Repo = string(fileparts(fileparts(fileparts(mfilename("fullpath")))));
            here = path;
            tc.addTeardown(@path, here);
            tc.addTeardown(@cd, pwd);                 % the script changes the folder
            tc.Tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
        end
    end

    methods (Static)
        function run_script(file)
            % In a function, so that the script's clear can't touch the test
            evalc("run(file)");
        end
    end

    methods
        function got = settings(tc, change)
            % Run the starter with some lines changed. Returns what it gave the runner
            text = string(fileread(fullfile(tc.Repo, "init_7ghz_p2p_starter_rev1.m")));
            change = [change; "raw.githubusercontent.com/nicklasorte", "raw.githubusercontent.invalid/nobody"];
            for k = 1:size(change, 1)
                tc.assertEqual(count(text, change(k, 1)), 1, change(k, 1));
                text = replace(text, change(k, 1), change(k, 2));
            end
            writelines(text, fullfile(tc.Tmp, "init_7ghz_p2p_starter_rev1.m"));
            writelines(["function result = run_7ghz_p2p_rev1(varargin)"
                "save(fullfile(fileparts(mfilename('fullpath')), 'given.mat'), 'varargin');"
                "result = struct(summary=table(1), status=""stand-in"", rev_folder=""R"", notes=strings(0, 1));"
                "end"], fullfile(tc.Tmp, "run_7ghz_p2p_rev1.m"));
            clear run_7ghz_p2p_rev1
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture(["p2pStart:Offline", "p2pStart:Missing"]));
            tc.run_script(fullfile(tc.Tmp, "init_7ghz_p2p_starter_rev1.m"));
            v = load(fullfile(tc.Tmp, "given.mat")).varargin;
            got = cell2struct(v(2:2:end), cellstr(string(v(1:2:end))), 2);
        end
    end

    methods (Test)
        function example_turns_on_every_part(tc)
            g = tc.settings(strings(0, 2));
            here = string(java.io.File(tc.Tmp).getCanonicalPath());
            same = @(f, want) tc.verifyEqual(string(java.io.File(f).getCanonicalPath()), here + filesep + want);
            same(g.workbook, "example.xlsx");
            same(g.rev_folder, fullfile("runs", "Rev1"));
            same(g.code_folder, "code");              % the census shapes go here, beside the starter
            same(g.terrain_folder, "terrain");
            for p = ["step5", "part4", "part6", "part7"]
                tc.verifyEqual([g.(p + "_reliability"), g.(p + "_mitigation_dB")], [50 0], p);
            end
            for p = ["step5", "part4", "part7"]
                tc.verifyEqual(string(g.(p + "_zone_type")), "radial", p);
            end
            tc.verifyEqual([g.kml_reliability, g.kml_mitigation_dB], [50 0]);
            tc.verifyTrue(g.tf_part5);
            tc.verifyEqual(string(g.part7_tract_test), "boundary");      % as the PEAs and urban areas
            tc.verifyEqual(string(g.locations), "all");
            tc.verifyEqual([g.cell_sim_data.reliability, g.cell_sim_data.mitigation_dB, g.cell_sim_data.grid_spacing], [50 0 20]);
            tc.verifyEqual(height(readtable(g.workbook)), 1);           % one made-up link

            % The real runner takes the same settings, up to the Rev folder: two receivers
            clear run_7ghz_p2p_rev1
            rmpath(tc.Tmp);
            cd(tc.Repo);
            r = gitrepo(tc.Repo);
            h = g;                                    % the same run on the pipeline's own values
            h.rev_folder = replace(string(g.rev_folder), "Rev1", "Rev2");
            h.cell_sim_data = struct(grid_spacing=20);
            for s = [g, h]
                args = reshape([cellstr(string(fieldnames(s))), struct2cell(s)].', 1, []);
                [~, out] = evalc("run_7ghz_p2p_rev1(args{:}, ""pipeline_url"", tc.Repo, ""pipeline_ref"", string(r.LastCommit.ID), ""stop_after"", ""rev_folder"")"); %#ok<ASGLU>
                tc.verifyEqual(out.status, "stopped after the Rev folder");
            end
            files = string({dir(fullfile(g.rev_folder, "*.mat")).name});
            files = setdiff(files(~startsWith(files, "cell_") & ~startsWith(files, "Rev")), "run_inputs.mat");
            tc.verifyGreaterThan(numel(files), 8);
            for f = [files, "cell_sim_data.mat"]      % every study input in the script is the pipeline's value
                tc.verifyEqual(load(fullfile(g.rev_folder, f)), load(fullfile(h.rev_folder, f)), f);
            end
            d = load(fullfile(g.rev_folder, "cell_sim_data.mat")).cell_sim_data;
            tc.verifySize(d, [3 size(d, 2)]);                            % the header and 2 ends
        end

        function stopping_early_and_other_inputs(tc)
            writetable(table(1), fullfile(tc.Tmp, "mine.xlsx"));
            g = tc.settings(["excel_file='example.xlsx'", "excel_file='mine.xlsx'"
                "stop_after='part7'", "stop_after='part2'"
                "rev_number=1;", "rev_number=4;"
                "mitigation_dB=0;", "mitigation_dB=[0 10];"]);
            tc.verifyTrue(endsWith(g.rev_folder, "Rev4"));
            tc.verifyTrue(endsWith(g.workbook, "mine.xlsx"));
            tc.verifyEqual(g.cell_sim_data.mitigation_dB, [0 10]);
            tc.verifyEqual(g.cell_sim_data.grid_spacing, 1);            % 20 km is for the example only
            tc.verifyEmpty(intersect(string(fieldnames(g)), ["part4_zone_type", "part6_reliability", "part7_zone_type", "tf_part5", "step5_zone_type"]));
        end

        function a_missing_workbook_stops_before_a_download(tc)
            tc.verifyError(@() tc.settings(["excel_file='example.xlsx'", "excel_file='nowhere.xlsx'"]), "p2pStart:Workbook");
        end
    end
end
