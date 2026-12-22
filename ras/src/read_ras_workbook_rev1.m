function in = read_ras_workbook_rev1(app, file)
%READ_RAS_WORKBOOK_REV1 Read and check the radio astronomy input workbook.
%   in = READ_RAS_WORKBOOK_REV1(app, file) reads the sheets Run, Locations,
%   Points, Levels, and Places (ras_input_columns_rev1 lists the inputs) and
%   returns a struct:
%     Run        struct, one field per run value
%     Locations  table, every site, with workbook_row
%     Points     table of antennas for array sites (may be empty)
%     Levels     table of protection levels, strictest first, with
%                protect_dbw_m2_hz = spfd_dbw_m2_hz - offset_below_dB, the
%                level that every calculation uses
%     Places     table of places to report (may be empty)
%   Points and Places can be missing or empty. A blank row is skipped.
%
%   Every problem in the workbook is collected, and one error lists them
%   all by sheet and cell, for example "Run!B5 (tx_height_m): blank".
%
%   Errors: ras:Workbook.
%
%   Built-ins: sheetnames, readcell. readtable isn't used: it turns text
%   it can't read into NaN without saying so.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    file (1, 1) string {mustBeFile}
end
cols = ras_input_columns_rev1();
have = sheetnames(file);
need = ["Run", "Locations", "Levels"];
if ~all(ismember(need, have))
    error("ras:Workbook", "%s has no sheet %s.", file, strjoin(need(~ismember(need, have)), ", "));
end
bad = strings(0, 1);

% Run: name in column A, value in column B
c = readcell(file, Sheet="Run", Range="A1");
c(:, end + 1:2) = {missing};
names = as_text(c(:, 1));
want = cols(cols.sheet == "Run", :);
unknown = find(names ~= "" & ~ismember(names, [want.name; "name"]));
for k = unknown.'
    bad(end + 1, 1) = "Run!A" + k + ": """ + names(k) + """ isn't a run value"; %#ok<AGROW> error path
end
in.Run = struct();
for k = 1:height(want)
    row = find(names == want.name(k));
    if numel(row) > 1
        bad(end + 1, 1) = "Run!A" + row(2) + " (" + want.name(k) + "): listed twice"; %#ok<AGROW>
        row = row(1);
    end
    if isempty(row)
        [v, msg] = check_cell(missing, want(k, :));
        where = "Run (" + want.name(k) + ")";
    else
        [v, msg] = check_cell(c{row, 2}, want(k, :));
        where = "Run!B" + row + " (" + want.name(k) + ")";
    end
    if msg ~= ""
        bad(end + 1, 1) = where + ": " + msg; %#ok<AGROW>
    end
    in.Run.(want.name(k)) = v;
end

% The table sheets: headers in row 1
for sheet = ["Locations", "Points", "Levels", "Places"]
    want = cols(cols.sheet == sheet, :);
    if ismember(sheet, have)
        [t, msg] = read_sheet(file, sheet, want);
        bad = [bad; msg]; %#ok<AGROW> four sheets
    else
        t = empty_table(want);
    end
    in.(sheet) = t;
end

% Rules across cells and sheets
bad = [bad; repeats(in.Locations, "data_label1", "Locations"); repeats(in.Levels, "level_name", "Levels")];
if height(in.Locations) == 0
    bad(end + 1, 1) = "Locations: no sites";
elseif ~any(in.Locations.run == 1)
    bad(end + 1, 1) = "Locations: no site has run = yes";
end
if height(in.Levels) == 0
    bad(end + 1, 1) = "Levels: no protection levels";
end
for sheet = ["Points", "Places"]
    t = in.(sheet);
    lost = ~ismember(t.data_label1, in.Locations.data_label1) & t.data_label1 ~= "";
    bad = [bad; sheet + " row " + t.workbook_row(lost) + ": " + t.data_label1(lost) + " isn't on Locations"]; %#ok<AGROW>
end
for name = ["Tpol", "tf_clutter"]
    if ~ismember(in.Run.(name), [0 1]) && ~isnan(in.Run.(name))
        bad(end + 1, 1) = "Run (" + name + "): must be 0 or 1"; %#ok<AGROW>
    end
end
if ~isempty(bad)
    error("ras:Workbook", "%s has %d problem(s):\n%s", file, numel(bad), strjoin("  " + bad, newline));
end
% Lowest percentage first: part 0 reads the first one
in.Run.reliability = unique(in.Run.reliability);
in.Run.mitigation_dB = unique(in.Run.mitigation_dB);
in.Levels.protect_dbw_m2_hz = in.Levels.spfd_dbw_m2_hz - in.Levels.offset_below_dB;   % what the run uses
in.Levels = sortrows(in.Levels, "protect_dbw_m2_hz");
end

% ------------------------------------------------------------------------
function [t, bad] = read_sheet(file, sheet, want)
bad = strings(0, 1);
c = readcell(file, Sheet=sheet, Range="A1");
t = empty_table(want);
if isempty(c)
    return
end
head = as_text(c(1, :));
lost = want.name(want.required & ~ismember(want.name, head));
if ~isempty(lost)
    bad = sheet + "!1: no column " + lost;
end
extra = head(head ~= "" & ~ismember(head, want.name));
if ~isempty(extra)
    bad = [bad; sheet + "!1: """ + extra(:) + """ isn't a column of this sheet"];
end
[u, ~, j] = unique(head(head ~= ""));
twice = u(accumarray(j(:), 1) > 1);
if ~isempty(twice)
    bad = [bad; sheet + "!1: column " + twice(:) + " is there twice"];
end
if ~isempty(bad)
    return
end
rows = find(any(as_text(c) ~= "", 2));
rows = rows(rows > 1);
n = numel(rows);
data = cell(n, height(want));
for k = 1:height(want)
    col = find(head == want.name(k), 1);
    for r = 1:n                          % one check per cell, to name the cell
        raw = missing;
        where = sheet + " row " + rows(r);
        if ~isempty(col)
            raw = c{rows(r), col};
            where = sheet + "!" + column_letters(col) + rows(r);
        end
        [data{r, k}, msg] = check_cell(raw, want(k, :));
        if msg ~= ""
            bad(end + 1, 1) = where + " (" + want.name(k) + "): " + msg; %#ok<AGROW> error path
        end
    end
end
if n > 0
    t = cell2table([data, num2cell(rows)], VariableNames=[want.name; "workbook_row"]);
end
end

function t = empty_table(want)
types = repmat("double", height(want), 1);
types(ismember(want.type, ["label", "text"])) = "string";
t = table(Size=[0, height(want) + 1], VariableTypes=[types; "double"], VariableNames=[want.name; "workbook_row"]);
end

function [v, msg] = check_cell(raw, w)
% One cell against its row of ras_input_columns_rev1
msg = "";
txt = as_text({raw});
is_text = ismember(w.type, ["label", "text"]);
if txt == ""
    if is_text
        v = "";
    else
        v = w.default;
    end
    if w.required
        msg = "blank";
    end
    return
end
switch w.type
    case "text"
        v = txt;
    case "label"
        v = txt;
        if ~matches(txt, regexpPattern("[A-Za-z0-9_\-]+"))
            msg = """" + txt + """ can hold only letters, digits, - and _";
        end
    case "yesno"
        v = NaN;
        if ismember(lower(txt), ["yes", "y", "1", "true"])
            v = 1;
        elseif ismember(lower(txt), ["no", "n", "0", "false"])
            v = 0;
        else
            msg = """" + txt + """ must be yes or no";
        end
    otherwise
        if isnumeric(raw)
            v = double(raw);
        elseif w.type == "list"
            v = str2double(split(strip(regexprep(txt, "[,;\s]+", " ")))).';
        else
            v = str2double(txt);
        end
        if any(~isfinite(v))
            msg = """" + txt + """ isn't a number";
            v = NaN;
        elseif any(v < w.min | v > w.max)
            msg = txt + " is outside " + w.min + " to " + w.max + " " + w.unit;
        end
end
end

function s = as_text(c)
% Cells as stripped strings, "" for blank; numbers keep 15 digits
s = strings(size(c));
for k = 1:numel(c)
    x = c{k};
    if isnumeric(x) || islogical(x)
        if ~isempty(x) && ~isnan(x)
            s(k) = compose("%.15g", double(x));
        end
    elseif ischar(x) || (isstring(x) && ~ismissing(x)) || isdatetime(x)
        s(k) = strip(replace(string(x), char(160), " "));
    end
end
end

function bad = repeats(t, name, sheet)
bad = strings(0, 1);
[~, first] = unique(lower(t.(name)), "stable");      % folder names ignore case on Windows and macOS
again = setdiff(1:height(t), first);
if ~isempty(again)
    bad = sheet + " row " + t.workbook_row(again) + ": " + t.(name)(again) + " is repeated";
end
end

function s = column_letters(k)
s = "";
while k > 0
    s = char('A' + mod(k - 1, 26)) + s;
    k = floor((k - 1) / 26);
end
end
