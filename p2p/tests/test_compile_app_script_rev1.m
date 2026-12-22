classdef test_compile_app_script_rev1 < matlab.unittest.TestCase
    %TEST_COMPILE_APP_SCRIPT_REV1 compile_7ghz_p2p_app_rev1: download and update, without compiling.
    %   Downloads from this checkout (or github.com for the libraries).
    %   Compiling takes minutes, so it's tried by hand, not here.
    %   Run with: runtests('test_compile_app_script_rev1')

    methods (Test)
        function downloads_updates_and_refuses_changes(tc)
            repo = string(fileparts(fileparts(fileparts(mfilename("fullpath")))));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(repo));
            tmp = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            code = fullfile(tmp, "code");
            before = path;
            head = string(gitrepo(repo).LastCommit.ID);
            get = @(varargin) compile_7ghz_p2p_app_rev1("code_folder", code, "tf_build", false, ...
                "pipeline_url", repo, "pipeline_ref", extractBefore(head, 8), varargin{:});
            r = get();
            tc.verifyEqual(r.commit, head);
            tc.verifyTrue(isfile(r.app_file));
            tc.verifyTrue(isfile(fullfile(r.app_folder, "build_p2p_app_rev1.m")));
            tc.verifyTrue(isfile(fullfile(code, "matlab_single_entry", "ext", "matlab_itm", "itm_pathloss_rev1.m")));
            for name = ["matlab_antenna_patterns", "census_2020_dataset", "itu_p2108"]
                tc.verifyTrue(isfolder(fullfile(code, name, ".git")), name);
            end
            tc.verifyEmpty(r.build_files);
            tc.verifyEqual(path, before, "the MATLAB path is put back");
            r2 = get();                                                   % an existing copy
            tc.verifyEqual(r2.commit, head);
            writelines("% changed", fullfile(code, "matlab_single_entry", "p2p", "setup_p2p_rev1.m"), WriteMode="append");
            tc.verifyError(@() get(), "p2pApp:Changed");
        end
    end
end
