classdef test_final_point_ready_rev1 < matlab.unittest.TestCase
    %TEST_FINAL_POINT_READY_REV1 The persistent exist check for part 1's final per-point files.
    %   Synthetic files only. Run with: runtests('test_final_point_ready_rev1')

    properties
        Tmp
        Files
        Digest = "a1b2c3"
    end

    methods (TestClassSetup)
        function paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end

    methods (TestMethodSetup)
        function three_ready_files(tc)
            % Three final files, each with its variable and part1_digest
            tc.Tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            vars = ["pathloss", "prop_mode", "clutter_loss"];
            tc.Files = fullfile(tc.Tmp, ["ITM_pathloss", "ITM_prop_mode", "P2108_clutter_loss"] + "_1_41_L1.mat");
            for k = 1:3
                S = struct(part1_digest=tc.Digest);
                S.(vars(k)) = (1:5).';
                save(tc.Files(k), "-struct", "S");
            end
        end
    end

    methods (Test)
        function all_ready(tc)
            tc.verifyTrue(final_point_ready_rev1(tc.Files, tc.Digest));
        end

        function missing_file_not_ready(tc)
            delete(tc.Files(3));
            tc.verifyFalse(final_point_ready_rev1(tc.Files, tc.Digest));
        end

        function other_digest_not_ready_and_kept(tc)
            % A stale file isn't ready, and isn't deleted (the next save replaces it)
            tc.verifyFalse(final_point_ready_rev1(tc.Files, "other"));
            tc.verifyTrue(all(isfile(tc.Files)));
        end

        function no_digest_not_ready_and_kept(tc)
            % A rev16-style file without part1_digest
            pathloss = (1:5).'; %#ok<NASGU>
            save(tc.Files(1), "pathloss");
            tc.verifyFalse(final_point_ready_rev1(tc.Files, tc.Digest));
            tc.verifyTrue(isfile(tc.Files(1)));
        end

        function garbage_file_deleted(tc)
            % Nick's persistent_var_exist_with_corruption deletes a file
            % that won't load; so does the port
            fid = fopen(tc.Files(2), "w"); fwrite(fid, uint8(mod(1:3000, 251))); fclose(fid);
            tc.verifyFalse(final_point_ready_rev1(tc.Files, tc.Digest));
            tc.verifyFalse(isfile(tc.Files(2)));
            tc.verifyTrue(isfile(tc.Files(1)) && isfile(tc.Files(3)));
        end

        function truncated_file_not_ready(tc)
            % A file cut short (a disk fault) can still load its first
            % variables without an error: here clutter_loss loads and
            % part1_digest (saved after it, variables are alphabetical) is
            % lost. It must not count as ready; part 1 then recomputes the
            % point and the atomic save replaces the file.
            b = fileread(tc.Files(3));
            fid = fopen(tc.Files(3), "w"); fwrite(fid, b(1:floor(end/2))); fclose(fid);
            tc.verifyFalse(final_point_ready_rev1(tc.Files, tc.Digest));
        end

        function checks_stop_at_first_missing(tc)
            % Files are checked in order; a missing first file means later
            % ones aren't read, so a corrupt later file is left for the next check
            delete(tc.Files(1));
            fid = fopen(tc.Files(2), "w"); fwrite(fid, uint8(1:100)); fclose(fid);
            tc.verifyFalse(final_point_ready_rev1(tc.Files, tc.Digest));
            tc.verifyTrue(isfile(tc.Files(2)));
        end
    end
end
