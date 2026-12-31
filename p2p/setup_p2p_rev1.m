function [info, folders] = setup_p2p_rev1(opts)
%SETUP_P2P_REV1 Paths and dependencies for the 7 GHz P2P pipeline in matlab_single_entry.
%   [info, folders] = SETUP_P2P_REV1() downloads the repos listed in
%   p2p/config/dependencies_p2p_rev1.csv into the code folder (cloned on
%   first use, then held at the listed commit on a pin_<ref> branch) and
%   adds to the path: matlab_single_entry's src, lib, ext/matlab_itm,
%   ext/FDR_itu_337/src, and data; each dependency's listed folders; and
%   p2p/src. info lists each dependency's commit, folder, and what was done
%   (cloned, pinned, ready).
%
%   Name-value options
%     code_folder  where the dependencies go (default: the folder that holds
%                  this matlab_single_entry copy)
%     extra_csv    another dependencies CSV with the same columns; its repos
%                  come after the listed ones (setup_ras_rev1)
%     add_paths    false returns the folders without adding them (tests)
%
%   matlab_single_entry's submodules (ext/matlab_itm, ext/FDR_itu_337) must
%   be present: clone with submodules, or run git submodule update --init.
%   A repo with uncommitted changes is never moved; that stops with
%   p2p:Dependency. No addpath when deployed.
%
%   Built-ins: gitclone, gitrepo, fetch, createBranch, switchBranch,
%   p2p_read_dependencies_rev1 (no git through system()).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    opts.code_folder (1, 1) string = ""
    opts.extra_csv (1, 1) string = ""
    opts.add_paths (1, 1) logical = true
end

p2p_root = string(fileparts(mfilename("fullpath")));
repo = fileparts(p2p_root);
code_folder = opts.code_folder;
if code_folder == ""
    code_folder = fileparts(repo);
end
need = [fullfile(repo, "ext", "matlab_itm", "itm_pathloss_rev1.m"), ...
        fullfile(repo, "ext", "FDR_itu_337", "src", "fdr_sm337_vec_rev1.m")];
missing = need(~isfile(need));
if ~isempty(missing)
    error("p2p:Dependency", "matlab_single_entry's submodules are missing (%s). Clone it with submodules, or run: git submodule update --init", ...
        strjoin(missing, ", "));
end

csv = fullfile(p2p_root, "config", "dependencies_p2p_rev1.csv");
% The reader lives in p2p/src, which isn't on the path yet when
% add_paths is false; add it only for this read
src_folder = fullfile(p2p_root, "src");
src_was_on = ismember(src_folder, split(string(path), pathsep));
if ~src_was_on
    addpath(src_folder);
end
deps = p2p_read_dependencies_rev1(csv);   % every row as text (red team RT-03)
if opts.extra_csv ~= ""
    deps = [deps; p2p_read_dependencies_rev1(opts.extra_csv)];
end
if ~src_was_on
    rmpath(src_folder);
end
n = height(deps);
info = table(deps.name, deps.ref, strings(n, 1), strings(n, 1), strings(n, 1), ...
    VariableNames=["name", "ref", "commit", "folder", "action"]);
if ~isfolder(code_folder)
    mkdir(code_folder);
end

% matlab_single_entry's folders first (highest on the path), then the
% dependencies, then p2p/src, the order the private repo used
folders = fullfile(repo, ["src"; "lib"; fullfile("ext", "matlab_itm"); fullfile("ext", "FDR_itu_337", "src"); "data"]);
for k = 1:n                          % a few repos
    folder = fullfile(code_folder, deps.name(k));
    ref = deps.ref(k);
    action = "ready";
    if startsWith(head_commit(folder), ref)
        commit = ref;                % already at its pin: no gitrepo (slow on network drives)
    else
        if ~isfolder(fullfile(folder, ".git"))
            fprintf("Downloading %s into %s\n", deps.url(k), folder);
            clone_with_retry(deps.url(k), folder);
            action = "cloned";
        end
        r = gitrepo(folder);
        if ~startsWith(r.LastCommit.ID, ref)
            if ~isempty(r.ModifiedFiles)
                error("p2p:Dependency", "%s has uncommitted changes; can't move it to %s.", folder, ref);
            end
            pin = "pin_" + ref;
            try
                switchBranch(r, pin);
            catch
                try
                    createBranch(r, pin, StartPoint=ref);
                catch
                    fetch(r);
                    createBranch(r, pin, StartPoint=ref);
                end
                switchBranch(r, pin);
            end
            r = gitrepo(folder);
            if action == "ready"
                action = "pinned";
            end
        end
        if ~startsWith(r.LastCommit.ID, ref)
            error("p2p:Dependency", "%s is at %s, not the listed %s.", deps.name(k), extractBefore(r.LastCommit.ID, 8), ref);
        end
        commit = extractBefore(r.LastCommit.ID, 8);
    end
    info.commit(k) = commit;
    info.folder(k) = folder;
    info.action(k) = action;
    folders = [folders; fullfile(folder, split(deps.paths(k), ";"))]; %#ok<AGROW>
end
folders = [folders; fullfile(p2p_root, "src")];

if opts.add_paths && ~isdeployed
    addpath(folders{end:-1:1});   % addpath puts the last argument first; keep list order
    for k = 1:n
        fprintf("%-24s %s  %s\n", info.name(k), info.commit(k), info.action(k));
    end
end
end

function clone_with_retry(url, folder)
% Clone a repo, with up to 3 tries
n_try = 3;
for t = 1:n_try
    try
        gitclone(url, folder, RecurseSubmodules=true);
        return
    catch e
        if isfolder(folder)
            rmdir(folder, "s");
        end
        if t == n_try
            error("p2p:Dependency", "Couldn't download %s after %d tries: %s", url, n_try, e.message);
        end
        pause(2*t);
    end
end
end

function c = head_commit(folder)
% The checked-out commit, read from .git files ("" if unknown)
c = "";
g = fullfile(folder, ".git");
if ~isfile(fullfile(g, "HEAD"))
    return
end
head = strtrim(string(fileread(fullfile(g, "HEAD"))));
if ~startsWith(head, "ref:")
    c = head;
    return
end
ref = strtrim(extractAfter(head, "ref:"));
if isfile(fullfile(g, ref))
    c = strtrim(string(fileread(fullfile(g, ref))));
elseif isfile(fullfile(g, "packed-refs"))
    tok = regexp(fileread(fullfile(g, "packed-refs")), "(?m)^([0-9a-f]{40}) " + regexptranslate("escape", ref) + "\s*$", "tokens", "once");
    if ~isempty(tok)
        c = string(tok{1});
    end
end
end
