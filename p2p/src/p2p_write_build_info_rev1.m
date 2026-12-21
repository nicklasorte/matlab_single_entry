function file = p2p_write_build_info_rev1(file)
%P2P_WRITE_BUILD_INFO_REV1 Write the commits a compiled app carries, since it has no .git folder.
%   file = P2P_WRITE_BUILD_INFO_REV1(file) writes a CSV with columns name
%   and commit: matlab_single_entry's checked-out commit and every row of
%   p2p/config/dependencies_p2p_rev1.csv, read now from this checkout with
%   p2p_pinned_commit_rev1. build_p2p_app_rev1 packs it into the app as
%   p2p_build_info_rev1.csv, and p2p_pinned_commit_rev1 reads it there.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    file (1, 1) string
end
p2p_root = fileparts(fileparts(mfilename("fullpath")));
deps = p2p_read_dependencies_rev1(fullfile(p2p_root, "config", "dependencies_p2p_rev1.csv"));
names = ["matlab_single_entry"; deps.name(:)];
commits = strings(numel(names), 1);
for k = 1:numel(names)
    commits(k) = p2p_pinned_commit_rev1(names(k));
end
writelines(["name,commit"; names + "," + commits], file);
end
