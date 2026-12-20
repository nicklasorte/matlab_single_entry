classdef test_server_status_rev3 < matlab.unittest.TestCase
    %TEST_SERVER_STATUS_REV3 Server heartbeat file without cd, with a bounded wait.
    %   Run with: runtests('test_server_status_rev3')

    properties
        Tmp
    end

    methods (TestClassSetup)
        function paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end

    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
        end
    end

    methods (Test)
        function writes_heartbeat_without_cd(tc)
            % Expected: <status_folder>/<computer name>.mat holding computer_name,
            % and the current folder unchanged
            here = pwd;
            server_status_rev3(1, 1, status_folder=tc.Tmp, force=true);
            d = dir(fullfile(tc.Tmp, "*.mat"));
            tc.verifyNumElements(d, 1);
            S = load(fullfile(d.folder, d.name));
            tc.verifyEqual(string(S.computer_name) + ".mat", string(d.name));
            tc.verifyEqual(pwd, here);
            tc.verifyEmpty(dir(fullfile(tc.Tmp, ".tmp_*")));
        end

        function unreachable_folder_returns(tc)
            % rev2 loops forever when Z: is missing. Expected: returns in a few
            % seconds (tries x 0.1 s), no error, current folder unchanged
            here = pwd;
            t = tic;
            server_status_rev3(1, 1, status_folder=fullfile(tc.Tmp, "no_such_drive", "Server_Status"), force=true, tries=10);
            tc.verifyLessThan(toc(t), 5);
            tc.verifyEqual(pwd, here);
        end

        function off_unless_asked_and_deployed(tc)
            % tf_server_status 0: nothing written. Not deployed and not forced
            % (any MATLAB session, as here): nothing written, as rev2.
            server_status_rev3(1, 0, status_folder=tc.Tmp, force=true);
            server_status_rev3(1, 1, status_folder=tc.Tmp);
            tc.verifyEmpty(dir(fullfile(tc.Tmp, "*.mat")));
        end

        function default_folder_is_z(tc)
            % Nick, 2026-12-19: keep the Z folder
            % The folder it uses is its output; with tf_server_status 0 nothing is written
            tc.verifyEqual(server_status_rev3(1, 0), "Z:\MATLAB\Server_Status");
        end
    end
end
