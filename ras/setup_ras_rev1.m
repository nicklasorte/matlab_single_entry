function [info, folders] = setup_ras_rev1(opts)
%SETUP_RAS_REV1 Paths and dependencies for the radio astronomy single entry pipeline.
%   [info, folders] = SETUP_RAS_REV1() runs p2p/setup_p2p_rev1 (which
%   downloads the pinned dependencies and lists parts 0 to 2) with the repos
%   in ras/config/dependencies_ras_rev1.csv added, then adds ras/src. No
%   addpath when deployed.
%
%   Name-value options, as setup_p2p_rev1: code_folder, add_paths.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    opts.code_folder (1, 1) string = ""
    opts.add_paths (1, 1) logical = true
end
ras_root = string(fileparts(mfilename("fullpath")));
p2p_root = fullfile(fileparts(ras_root), "p2p");
was_on = ismember(p2p_root, split(string(path), pathsep));
if ~was_on && ~isdeployed
    addpath(p2p_root);
end
[info, folders] = setup_p2p_rev1(code_folder=opts.code_folder, ...
    extra_csv=fullfile(ras_root, "config", "dependencies_ras_rev1.csv"), add_paths=opts.add_paths);
if ~was_on && ~isdeployed
    rmpath(p2p_root);
end
folders = [folders; fullfile(ras_root, "src")];
if opts.add_paths && ~isdeployed
    addpath(folders(end));
end
end
