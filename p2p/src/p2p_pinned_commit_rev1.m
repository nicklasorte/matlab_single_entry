function c = p2p_pinned_commit_rev1(name)
%P2P_PINNED_COMMIT_REV1 The commit of a repo the 7 GHz P2P pipeline uses.
%   c = P2P_PINNED_COMMIT_REV1(name) returns a short commit hash:
%     "matlab_single_entry"  the commit checked out in the matlab_single_entry
%                            copy that holds this file (read from its .git
%                            files), since the pipeline code lives there
%     any other name         its ref in p2p/config/dependencies_p2p_rev1.csv
%   Part 1 puts these commits in its digest, so a code change recomputes.
%
%   Errors: p2p:Dependency when the commit can't be found (for example, a
%   copy downloaded as a zip, with no .git folder).
%
%   Built-ins: fileread, regexp, readtable (no git through system()).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    name (1, 1) string
end
p2p_root = fileparts(fileparts(mfilename("fullpath")));          % .../matlab_single_entry/p2p
if name == "matlab_single_entry"
    repo = fileparts(p2p_root);
    c = head_commit(repo);
    if c == ""
        error("p2p:Dependency", "Can't read the checked-out commit of %s (no .git folder?). Download it with git.", repo);
    end
    c = extractBefore(c, 8);
    return
end
csv = fullfile(p2p_root, "config", "dependencies_p2p_rev1.csv");
if ~isfile(csv)
    error("p2p:Dependency", "Can't find %s.", csv);
end
o = detectImportOptions(csv, Delimiter=",", TextType="string", VariableNamingRule="preserve");
o = setvartype(o, o.VariableNames, "string");    % a ref like 08081e4 would read as a number
t = readtable(csv, o);
c = t.ref(t.name == name);
if ~isscalar(c)
    error("p2p:Dependency", "%s isn't listed once in %s.", name, csv);
end
end

function c = head_commit(folder)
% The checked-out commit, read from .git files ("" if unknown). A .git file
% (a worktree or submodule) points to the real git folder.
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
if isfile(fullfile(g, ref))
    c = strtrim(string(fileread(fullfile(g, ref))));
elseif isfile(fullfile(g, "packed-refs"))
    tok = regexp(fileread(fullfile(g, "packed-refs")), "(?m)^([0-9a-f]{40}) " + regexptranslate("escape", ref) + "\s*$", "tokens", "once");
    if ~isempty(tok)
        c = string(tok{1});
    end
end
end
