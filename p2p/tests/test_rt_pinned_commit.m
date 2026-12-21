classdef test_rt_pinned_commit < matlab.unittest.TestCase
    %TEST_RT_PINNED_COMMIT Red team failing tests for p2p_pinned_commit_rev1 (red team review 2026-12-21, matlab_single_entry 6de06fd).
    %   Builds fake repo layouts in a temporary folder, copies
    %   p2p_pinned_commit_rev1.m into each, and calls that copy from its own
    %   folder. Synthetic hashes and URLs only. DRAFT//PRE-DECISIONAL.

    properties
        Tmp
        Src
    end

    methods (TestClassSetup)
        function setup_paths(tc)
            root = fileparts(fileparts(mfilename("fullpath")));
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(pwd));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, "src")));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            [~, folders] = setup_p2p_rev1(add_paths=false);
            for p = folders.'
                tc.applyFixture(matlab.unittest.fixtures.PathFixture(p));
            end
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fileparts(mfilename("fullpath"))));
        end
    end

    methods (TestMethodSetup)
        function temp(tc)
            tc.Tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            tc.Src = which("p2p_pinned_commit_rev1");
            tc.assertNotEmpty(tc.Src);
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(pwd));
        end
    end

    methods
        function r = repo(tc, name)
            r = fullfile(tc.Tmp, name);
            mkdir(fullfile(r, "p2p", "src")); mkdir(fullfile(r, "p2p", "config"));
            copyfile(tc.Src, fullfile(r, "p2p", "src"));
        end
        function c = call(~, r, name)
            here = cd(fullfile(r, "p2p", "src"));
            back = onCleanup(@() cd(here));
            c = p2p_pinned_commit_rev1(name);
        end
    end

    methods (Test)
        function rt01_numeric_looking_ref_drops_rows(tc)
            % RT-03. Rows 1 to 3 have refs 1f43413, ef60cca, e31f779 (text);
            % row 4 has 4417e12, which reads as the number 4.417e15.
            % detectImportOptions then starts the data at the row whose ref
            % is numeric, so rows 1 to 3 disappear. Expected, by reading the
            % file: itu_p2108 -> "e31f779". 6de06fd: p2p:Dependency.
            r = tc.repo("csv");
            writelines(["name,url,ref,paths,purpose"
                "matlab_antenna_patterns,https://example.invalid/a.git,1f43413,src,x"
                "census_2020_dataset,https://example.invalid/b.git,ef60cca,data,x"
                "itu_p2108,https://example.invalid/c.git,e31f779,src,x"
                "new_lib,https://example.invalid/d.git,4417e12,src,x"], ...
                fullfile(r, "p2p", "config", "dependencies_p2p_rev1.csv"));
            tc.verifyEqual(string(tc.call(r, "itu_p2108")), "e31f779");
            tc.verifyEqual(string(tc.call(r, "new_lib")), "4417e12");
        end

        function rt02_worktree_branch(tc)
            % RT-08. A `git worktree add` copy: .git is a file pointing to
            % <main>/.git/worktrees/wt, whose HEAD is ref: refs/heads/feature;
            % the ref lives in the common dir <main>/.git/refs/heads/feature
            % (named by worktrees/wt/commondir = ../..). Expected: "aaaaaaa".
            % 6de06fd looks only in worktrees/wt and stops with p2p:Dependency.
            main = fullfile(tc.Tmp, "main", ".git");
            mkdir(fullfile(main, "refs", "heads")); mkdir(fullfile(main, "worktrees", "wt"));
            writelines(string(repmat('a', 1, 40)), fullfile(main, "refs", "heads", "feature"));
            writelines("ref: refs/heads/feature", fullfile(main, "worktrees", "wt", "HEAD"));
            writelines("../..", fullfile(main, "worktrees", "wt", "commondir"));
            r = tc.repo("wt");
            writelines("gitdir: " + string(fullfile(main, "worktrees", "wt")), fullfile(r, ".git"));
            tc.verifyEqual(string(tc.call(r, "matlab_single_entry")), "aaaaaaa");
        end
    end
end
