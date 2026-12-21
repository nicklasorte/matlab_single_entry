classdef test_stable_hash_rev1 < matlab.unittest.TestCase
    %TEST_STABLE_HASH_REV1 stable_hash_rev1 gives the same hash in every MATLAB session.
    %   keyHash, which input_hash used before, gives a different value in
    %   each session for the same input (checked 2026-12-21), so a rerun in
    %   a new session couldn't tell which locations were unchanged. The
    %   expected values below were computed outside MATLAB, in Python
    %   (hashlib.sha256), from the byte layout stable_hash_rev1 documents.
    %   Run with: runtests('test_stable_hash_rev1')

    methods (TestClassSetup)
        function setup(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
        end
    end

    methods (Test)
        function known_value(tc)
            % {'abc', 1.5, [1 2 3], true, ''}: Python gives e698692c27df7cca
            tc.verifyEqual(stable_hash_rev1({'abc', 1.5, [1 2 3], true, ''}), 'e698692c27df7cca');
        end

        function one_value_changed(tc)
            % [1 2 3] -> [1 2 4]: Python gives b18fe2088aee1f83
            tc.verifyEqual(stable_hash_rev1({'abc', 1.5, [1 2 4], true, ''}), 'b18fe2088aee1f83');
        end

        function same_in_another_session(tc)
            % A batch job is a separate MATLAB session
            tc.assumeNotEmpty(ver("parallel"), "needs Parallel Computing Toolbox");
            tc.assumeEmpty(getCurrentTask(), "already on a worker: can't start a batch job from here");
            v = {'abc', 1.5, [1 2 3], true, ''; "x", int8(4), {2, 'y'}, struct(b=1, a="z"), NaN};
            here = stable_hash_rev1(v);
            j = batch(parcluster, @stable_hash_rev1, 1, {v}, AdditionalPaths={fileparts(which("stable_hash_rev1"))}, AutoAddClientPath=false);
            tc.addTeardown(@() delete(j));
            wait(j);
            out = fetchOutputs(j);
            tc.verifyEqual(out{1}, here);
        end

        function types_and_shapes_count(tc)
            % A number and the same digits as text, a row and a column, and
            % field order all give different hashes, or the same where they
            % should (struct fields are sorted)
            tc.verifyNotEqual(stable_hash_rev1({1}), stable_hash_rev1({'1'}));
            tc.verifyNotEqual(stable_hash_rev1({[1 2]}), stable_hash_rev1({[1; 2]}));
            tc.verifyEqual(stable_hash_rev1(struct(a=1, b=2)), stable_hash_rev1(struct(b=2, a=1)));
            tc.verifyEqual(strlength(string(stable_hash_rev1(pi))), 16);
        end

        function unsupported_type_errors(tc)
            tc.verifyError(@() stable_hash_rev1({@sin}), "single_entry:Hash");
            tc.verifyError(@() stable_hash_rev1(1 + 2i), "single_entry:Hash");
        end

        function cell_sim_data_uses_it(tc)
            % input_hash is stable_hash_rev1 of the row with the hash blank
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "tests")));
            run = test_cell_sim_data_rev1.synthetic_run();
            c = build_cell_sim_data_rev1(1, test_cell_sim_data_rev1.synthetic_locations(), run);
            h = find(strcmp(c(1, :), 'input_hash'));
            row = c(2, :);
            row{h} = '';
            tc.verifyEqual(c{2, h}, stable_hash_rev1(row));
        end
    end
end
