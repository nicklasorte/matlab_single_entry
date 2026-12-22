function links = read_p2p_links_rev1(app, file, opts)
%READ_P2P_LINKS_REV1 Read and check a P2P links workbook.
%   links = READ_P2P_LINKS_REV1(app, file) reads the links sheet of a P2P
%   study links workbook (the iQ.link "Revised Table for FCC" layout) into
%   a table with one row per link and the workbook's own column names
%   (VariableNamingRule="preserve"). It checks:
%     - every column the zone pipeline uses is present
%     - each "Study LINK ID" is present and unique
%     - the site A and site B coordinates are present and in range
%   The Original Freq columns (Freq2 to Freq4 are optional) must each hold
%   one frequency from 1000 to 20000 MHz, 0, or nothing. Anything else,
%   such as two frequencies in one cell, is an error.
%   Missing antenna data or frequencies are not errors here;
%   p2p_receive_sites_rev1 reports them per receive site.
%
%   Name-value options:
%     sheet  sheet name (default "Revised Table for FCC")
%
%   Output: links, a table. It adds one column, workbook_row, the Excel
%   row of each link, for error messages.
%
%   Errors: p2p:Links.
%
%   Built-ins: detectImportOptions, readtable.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    file (1, 1) string {mustBeFile}
    opts.sheet (1, 1) string = "Revised Table for FCC"
end

o = detectImportOptions(file, Sheet=opts.sheet, VariableNamingRule="preserve");
freq_cols = reshape(["A_Original Freq"; "B_Original Freq"] + (1:4), 1, []);   % Freq2 to Freq4 are optional
freq_cols = intersect(freq_cols, string(o.VariableNames), "stable");
o = setvartype(o, freq_cols, "string");      % detection can read a nearly empty column as text
links = readtable(file, o);
for name = freq_cols
    [links.(name), bad] = frequency_numbers(links.(name));
    if any(bad)
        error("p2p:Links", "%s, sheet ""%s"", link row %d: %s must be blank, 0, or one frequency from 1000 to 20000 MHz.", ...
            file, opts.sheet, find(bad, 1), name);
    end
end

missing = setdiff(p2p_link_columns(), string(links.Properties.VariableNames), "stable");
if ~isempty(missing)
    error("p2p:Links", "%s, sheet ""%s"": no column %s.", file, opts.sheet, ...
        strjoin("""" + missing + """", ", "));
end

% Excel row of each table row: the first data row of the import range
first_row = str2double(regexp(string(o.DataRange), "\d+", "match", "once"));
if isnan(first_row)
    first_row = 2;
end
links.workbook_row = (first_row:first_row + height(links) - 1).';

ids = strip(string(links.("Study LINK ID")));
blank = ismissing(ids) | ids == "";
if any(blank)
    error("p2p:Links", "Excel row %d: Study LINK ID is blank.", links.workbook_row(find(blank, 1)));
end
[~, first] = unique(ids, "stable");
if numel(first) < numel(ids)
    dup = unique(ids(setdiff(1:numel(ids), first)));
    error("p2p:Links", "Study LINK ID is not unique: %s.", strjoin(dup, ", "));
end
links.("Study LINK ID") = ids;

for s = ["A", "B"]
    lat = links.(s + "_LAT_WGS84");
    lon = links.(s + "_LON_WGS84");
    bad = ~isfinite(lat) | ~isfinite(lon) | abs(lat) > 90 | abs(lon) > 180;
    if any(bad)
        k = find(bad, 1);
        error("p2p:Links", "Excel row %d (link %s): site %s coordinates are missing or out of range.", ...
            links.workbook_row(k), ids(k), s);
    end
end
end

function [v, bad] = frequency_numbers(txt)
% One plain number per cell. str2double alone reads "7300,7400" as 73007400
% and "7300i" as a complex number (red team CR-01).
txt = strtrim(txt);
txt(ismissing(txt)) = "";
blank = txt == "" | lower(txt) == "nan";
v = NaN(size(txt));
plain = matches(txt, digitsPattern + optionalPattern("." + digitsPattern(0, Inf)));
v(plain) = str2double(txt(plain));
bad = ~blank & ~(v == 0 | (v >= 1000 & v <= 20000));
end

function names = p2p_link_columns()
% Columns the pipeline reads, site A and site B.
per_site = ["LAT_WGS84", "LON_WGS84", "RAD_BW", "Original Freq1", "ANT_GAIN", "ANT_DIA", ...
    "ANT_HT", "ANT_3DBBW", "SITE_GND_HT"];
names = ["Study LINK ID", "A_" + per_site, "B_" + per_site];
end
