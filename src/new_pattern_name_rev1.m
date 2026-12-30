function name = new_pattern_name_rev1(app, header, row)
%NEW_PATTERN_NAME_REV1 sector_sweep or tabulated when the row names one of them, and "" for every other row.
%   Part 0 and Part 2 treat these two patterns in ways that would change older
%   patterns' results, so both ask here. It never stops: a row that worked
%   before the two names existed, whatever its Antenna_Pattern_Str holds, gives "".
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    header (1, :) string
    row (1, :) cell
end
name = "";
for k = find(matches(header, "Antenna_Pattern_Str"))
    x = row{k};
    if (ischar(x) || isstring(x)) && isscalar(string(x)) && ismember(strip(string(x)), ["sector_sweep", "tabulated"])
        name = strip(string(x));
        return
    end
end
end
