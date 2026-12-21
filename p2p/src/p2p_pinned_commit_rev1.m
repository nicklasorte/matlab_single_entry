function c = p2p_pinned_commit_rev1(name, opts)
%P2P_PINNED_COMMIT_REV1 The commit of a repo the 7 GHz P2P pipeline uses.
%   c = P2P_PINNED_COMMIT_REV1(name) returns a short commit hash:
%     "matlab_single_entry"  the commit checked out in the matlab_single_entry
%                            copy that holds this file (read from its .git
%                            files), since the pipeline code lives there
%     any other name         its ref in p2p/config/dependencies_p2p_rev1.csv
%   Part 1 puts these commits in its digest, so a code change recomputes.
%
%   c = P2P_PINNED_COMMIT_REV1(name, build_info=file) reads the commit from
%   file instead: a CSV with columns name and commit that
%   p2p_write_build_info_rev1 writes when the app is built. A compiled app
%   has no .git folder, so there (isdeployed) the function reads
%   p2p_build_info_rev1.csv, packed with the app, by default.
%
%   Errors: p2p:Dependency when the commit can't be found (for example, a
%   copy downloaded as a zip, with no .git folder).
%
%   Built-ins: fileread, regexp, readtable (no git through system()).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    name (1, 1) string
    opts.build_info (1, 1) string = ""
end
build_info = opts.build_info;
if build_info == "" && isdeployed
    build_info = string(which("p2p_build_info_rev1.csv"));
    if build_info == ""
        error("p2p:Dependency", "This compiled app has no p2p_build_info_rev1.csv; rebuild it with build_p2p_app_rev1.");
    end
end
if build_info ~= ""
    t = readlines(build_info);
    t = t(strlength(strtrim(t)) > 0);
    parts = split(t(2:end), ",", 2);
    c = parts(parts(:, 1) == name, 2);
    if ~isscalar(c)
        error("p2p:Dependency", "%s isn't listed once in %s.", name, build_info);
    end
    return
end
p2p_root = fileparts(fileparts(mfilename("fullpath")));          % .../matlab_single_entry/p2p
if name == "matlab_single_entry"
    repo = fileparts(p2p_root);
    c = head_commit(repo);
    if c == ""
        error("p2p:Dependency", "Can't read the checked-out commit of %s (no .git folder?). Download it with git.", repo);
    end
    if strlength(c) < 7 || ~all(isstrprop(char(c), "xdigit"))
        error("p2p:Dependency", "The checked-out commit of %s reads as ""%s"", not a commit.", repo, c);
    end
    c = extractBefore(c, 8);
    return
end
csv = fullfile(p2p_root, "config", "dependencies_p2p_rev1.csv");
t = p2p_read_dependencies_rev1(csv);             % every row as text (red team RT-03)
c = t.ref(t.name == name);
if ~isscalar(c)
    error("p2p:Dependency", "%s isn't listed once in %s.", name, csv);
end
end

function c = head_commit(folder)
% The checked-out commit, read from .git files ("" if unknown). A .git file
% (a worktree or submodule) points to the real git folder. A worktree keeps
% its branch refs in the shared git folder that its commondir file names
% (red team RT-08), so refs are looked up there too.
c = "";
g = fullfile(folder, ".git");
if isfile(g)
    t = strtrim(string(fileread(g)));
    if startsWith(t, "gitdir:")
        g = strtrim(extractAfter(t, "gitdir:"));
        if ~isfolder(g)
            g = fullfile(folder, g);
        end
    end
end
if ~isfile(fullfile(g, "HEAD"))
    return
end
head = strtrim(string(fileread(fullfile(g, "HEAD"))));
if ~startsWith(head, "ref:")
    c = head;
    return
end
ref = strtrim(extractAfter(head, "ref:"));
dirs = g;
if isfile(fullfile(g, "commondir"))
    common = strtrim(string(fileread(fullfile(g, "commondir"))));
    if ~(startsWith(common, ["/", "\"]) || contains(common, ":"))
        common = fullfile(g, common);             % relative to the worktree's git folder
    end
    dirs = [g, common];
end
for d = dirs                                      % loose ref, then packed, in each folder
    if isfile(fullfile(d, ref))
        c = strtrim(string(fileread(fullfile(d, ref))));
        return
    end
    if isfile(fullfile(d, "packed-refs"))
        tok = regexp(fileread(fullfile(d, "packed-refs")), "(?m)^([0-9a-f]{40}) " + regexptranslate("escape", ref) + "\s*$", "tokens", "once");
        if ~isempty(tok)
            c = string(tok{1});
            return
        end
    end
end
end
