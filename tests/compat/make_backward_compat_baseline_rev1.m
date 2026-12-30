function sha = make_backward_compat_baseline_rev1(repo, folder)
%MAKE_BACKWARD_COMPAT_BASELINE_REV1 Freeze the results of a copy of this repository.
%   sha = MAKE_BACKWARD_COMPAT_BASELINE_REV1(repo, folder) runs
%   backward_compat_run_rev1 with the code in repo, a clean copy at the commit
%   to freeze, and saves baseline.mat and the two Rev folders in folder. It
%   returns the SHA-256 of baseline.mat. Put it in baseline_rev1.csv.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    repo (1, 1) string {mustBeFolder}
    folder (1, 1) string
end
if isfile(fullfile(folder, "baseline.mat"))
    error("single_entry:Compat", "%s already has a baseline.", folder);
end
here = path;
back = onCleanup(@() path(here));
addpath(fullfile(repo, "ras"));
setup_ras_rev1();
results = backward_compat_run_rev1(folder);
made_with = struct(commit=string(gitrepo(repo).LastCommit.ID), release=string(version), computer=string(computer("arch")));
save(fullfile(folder, "baseline.mat"), "results", "made_with", "-v7.3");
sha = file_sha256_rev1(fullfile(folder, "baseline.mat"));
fprintf("%s  %s\n", made_with.commit, sha);
end
