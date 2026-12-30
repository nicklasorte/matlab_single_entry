function v = cell_option_rev1(app, header, row, name)
%CELL_OPTION_REV1 An optional cell_sim_data value: [] without the column or with a blank cell.
%   v = CELL_OPTION_REV1(app, header, row, name) returns the row's value in
%   column name. It is [] when the column isn't there, or when the cell is [],
%   NaN, missing, or empty text. A [] means the behavior from before the
%   column existed (docs/PLAN_SINGLE_ENTRY_EXPANSION.md).
%
%   Text comes back as a string with no spaces at either end, and other values
%   as they are.
%
%   Errors: single_entry:CellOption (the column is there more than once).
%   Built-ins: matches, ismissing, strip.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    header (1, :) string
    row (1, :) cell
    name (1, 1) string
end
v = [];
k = find(matches(header, name));
if isempty(k)
    return
elseif ~isscalar(k)
    error("single_entry:CellOption", "cell_sim_data has %d %s columns.", numel(k), name);
end
x = row{k};
if ischar(x) || isstring(x)
    x = strip(string(x));
    if isempty(x) || (isscalar(x) && (ismissing(x) || x == ""))
        return
    end
elseif isempty(x) || (isscalar(x) && ~iscell(x) && any(ismissing(x)))
    return
end
v = x;
end
