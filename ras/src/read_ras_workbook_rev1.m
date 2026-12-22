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
%   The tower inputs have to suit tower_model: fixed needs bs_eirp_dbm and
%   tx_height_m; imt_matlab needs bs_environment and eirp_density_dbm_mhz.
%
%   A cell with an Excel error (#N/A, #REF!) is a problem too, and so is a
%   place within 1 km of an antenna or a search area that crosses 180
%   degrees longitude.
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
bad = error_cells(file, unique(cols.sheet));      % readcell reads #N/A and the like as blank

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
run_cell = "Run (" + want.name + ")";            % where each run value is, for messages
run_bad = false(height(want), 1);
for k = 1:height(want)
    row = find(names == want.name(k));
    if numel(row) > 1
        bad(end + 1, 1) = "Run!A" + row(2) + " (" + want.name(k) + "): listed twice"; %#ok<AGROW>
        row = row(1);
    end
    if isempty(row)
        [v, msg] = check_cell(missing, want(k, :));
    else
        [v, msg] = check_cell(c{row, 2}, want(k, :));
        run_cell(k) = "Run!B" + row + " (" + want.name(k) + ")";
    end
    if msg ~= ""
        bad(end + 1, 1) = run_cell(k) + ": " + msg; %#ok<AGROW>
        run_bad(k) = true;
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
bad = [bad; tower_problems(in, cols(cols.sheet == "Run", :), run_cell, run_bad)];
if isempty(bad)
    bad = distance_problems(in);
end
if ~isempty(bad)
    error("ras:Workbook", "%s has %d problem(s):\n%s", file, numel(bad), strjoin("  " + bad, newline));
end
% Lowest percentage first: part 0 reads the first one
in.Run.reliability = unique(in.Run.reliability);
in.Run.mitigation_dB = unique(in.Run.mitigation_dB);
in.Run.eirp_density_dbm_mhz = unique(in.Run.eirp_density_dbm_mhz);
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
    elseif w.type == "choice"
        words = [split(w.choices); ""];
        v = words(min([w.default, numel(words)]));     % NaN, no default: ""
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
    case "choice"
        v = lower(txt);
        if ~ismember(v, split(w.choices))
            msg = """" + txt + """ must be " + replace(w.choices, " ", " or ");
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
        if islogical(raw)                % TRUE isn't 1 here
            v = NaN;
            txt = upper(string(raw));
        elseif isnumeric(raw)
            v = double(raw);
        elseif w.type == "list"
            v = str2double(split(strip(regexprep(txt, "[,;\s]+", " ")))).';
        else
            v = str2double(txt);
        end
        if any(~isfinite(v)) || ~isreal(v)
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

function bad = error_cells(file, sheets)
% Cells holding an Excel error, from the workbook's XML: readcell returns
% them as missing, and its ImportErrorRule needs a type for every column.
bad = strings(0, 1);
folder = string(tempname);
unzip(file, folder);
done = onCleanup(@() rmdir(folder, "s"));
book = fileread(fullfile(folder, "xl", "workbook.xml"));
rels = fileread(fullfile(folder, "xl", "_rels", "workbook.xml.rels"));
tags = string(regexp(book, "<(?:\w+:)?sheet\s[^>]*>", "match"));
links = string(regexp(rels, "<Relationship\s[^>]*>", "match"));
for tag = tags                             % one per sheet
    name = attribute(tag, "name");
    if ~ismember(name, sheets)
        continue
    end
    link = links(arrayfun(@(x) attribute(x, "Id") == attribute(tag, "r:id"), links));
    target = attribute(link(1), "Target");
    if startsWith(target, "/")
        part = fullfile(folder, extractAfter(target, 1));
    else
        part = fullfile(folder, "xl", target);
    end
    cells = string(regexp(fileread(part), "<(?:\w+:)?c\s[^>]*>", "match"));
    for c = cells(contains(cells, "t=""e"""))
        bad(end + 1, 1) = name + "!" + attribute(c, "r") + ": an Excel error (such as #N/A)"; %#ok<AGROW> error path
    end
end
end

function v = attribute(tag, name)
v = string(regexp(tag, "\s" + name + "=""([^""]*)""", "tokens", "once"));
if isempty(v)
    v = "";
end
end

function bad = tower_problems(in, want, where, already)
% Which tower inputs go with which tower_model. An input the model doesn't
% use is a problem, not ignored. where names each run value's cell; already
% marks the cells that have a problem listed.
bad = strings(0, 1);
r = in.Run;
at = @(name) find(want.name == name);
if already(at("tower_model"))
    return
end
imt_only = ["bs_environment", "eirp_density_dbm_mhz", "activity_factor", "num_mc", "seed"];
if r.tower_model == "imt_matlab"
    need = ["bs_environment", "eirp_density_dbm_mhz"];
    unused = "bs_eirp_dbm";
else
    need = ["bs_eirp_dbm", "tx_height_m"];
    unused = imt_only;
end
for name = [need, unused]
    k = at(name);
    if already(k)
        continue
    end
    is_blank = isequal(r.(name), "") || (isnumeric(r.(name)) && all(isnan(r.(name))));
    if ismember(name, need) && is_blank
        bad(end + 1, 1) = where(k) + ": blank; tower_model " + r.tower_model + " needs it"; %#ok<AGROW>
    elseif ismember(name, unused) && ~is_blank && ~isequal(r.(name), want.default(k))
        bad(end + 1, 1) = where(k) + ": tower_model " + r.tower_model + " doesn't use it; leave it blank"; %#ok<AGROW>
    end
end
if r.tower_model == "imt_matlab"
    row = in.Locations.workbook_row(~isnan(in.Locations.bs_eirp_dbm));
    bad = [bad; "Locations row " + row + " (bs_eirp_dbm): tower_model imt_matlab doesn't use it; leave it blank"];
    for name = ["num_mc", "seed"]
        if ~already(at(name)) && r.(name) ~= round(r.(name))
            bad(end + 1, 1) = where(at(name)) + ": must be a whole number"; %#ok<AGROW>
        end
    end
end
end

function bad = distance_problems(in)
% Checks that need good coordinates: run after every cell has passed
bad = strings(0, 1);
wgs = wgs84Ellipsoid("km");
run = in.Locations(in.Locations.run == 1, :);
for k = 1:height(run)
    a = in.Points(in.Points.data_label1 == run.data_label1(k), :);
    if height(a) == 0
        a = run(k, :);
    end
    % A blank radius is checked once area mode has set it (ras_resolve_inputs_rev1)
    if ~isnan(in.Run.max_radius_km) && ras_crosses_180_rev1(a.latitude, a.longitude, in.Run.max_radius_km)
        bad(end + 1, 1) = "Locations row " + run.workbook_row(k) + ": the search area of " + run.data_label1(k) + ...
            " crosses 180 degrees longitude, which the zones can't handle; lower max_radius_km"; %#ok<AGROW>
    end
    p = in.Places(in.Places.data_label1 == run.data_label1(k), :);
    for m = 1:height(p)
        if any(distance(p.latitude(m), p.longitude(m), a.latitude, a.longitude, wgs) < 1)
            bad(end + 1, 1) = "Places row " + p.workbook_row(m) + ": " + p.place_name(m) + " is within 1 km of " + ...
                run.data_label1(k) + "; the path loss model starts at 1 km"; %#ok<AGROW>
        end
    end
end
end
