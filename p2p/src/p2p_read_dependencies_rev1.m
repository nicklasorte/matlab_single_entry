function deps = p2p_read_dependencies_rev1(csv)
%P2P_READ_DEPENDENCIES_REV1 Read a dependencies CSV with every value as text.
%   deps = P2P_READ_DEPENDENCIES_REV1(csv) reads a dependencies file
%   (columns name, url, ref, paths, purpose; one header row) into a table
%   of strings, every row kept, spaces around values trimmed, quoted values
%   with commas read whole. setup_p2p_rev1 and p2p_pinned_commit_rev1 both
%   read p2p/config/dependencies_p2p_rev1.csv through it.
%
%   detectImportOptions was the reader before: a ref that looks like a
%   number (4417e12, 0812345) made it take that row as the first data row
%   and drop the rows above it, even with every column set to string
%   (red team RT-03, 2026-12-21). Here the header row and the types are
%   fixed, so nothing is detected.
%
%   Errors: p2p:Dependency (no file, or a header without name and ref).
%
%   Built-ins: readlines (header), delimitedTextImportOptions, readtable.

arguments
    csv (1, 1) string
end
if ~isfile(csv)
    error("p2p:Dependency", "Can't find %s.", csv);
end
lines = readlines(csv, EmptyLineRule="skip");
if isempty(lines)
    error("p2p:Dependency", "%s is empty.", csv);
end
header = strtrim(split(lines(1), ","));
if ~all(ismember(["name", "ref"], header))
    error("p2p:Dependency", "%s needs a header row with name and ref.", csv);
end
o = delimitedTextImportOptions(NumVariables=numel(header), VariableNames=header, ...
    VariableTypes=repmat("string", 1, numel(header)), Delimiter=",", DataLines=[2 Inf], ...
    EmptyLineRule="skip", ExtraColumnsRule="ignore");
o = setvaropts(o, header, WhitespaceRule="trim", QuoteRule="remove");
o.VariableNamingRule = "preserve";
deps = readtable(csv, o);
end
