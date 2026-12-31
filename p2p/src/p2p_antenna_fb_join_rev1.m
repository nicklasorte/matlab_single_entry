function [sites, report] = p2p_antenna_fb_join_rev1(sites, fb_table_file)
%P2P_ANTENNA_FB_JOIN_REV1 Front-to-back ratio of each receive site's antenna model, from a sourced table.
%   [sites, report] = P2P_ANTENNA_FB_JOIN_REV1(sites, fb_table_file) adds
%   to sites (a table with ant_model and ant_manufacturer, as
%   p2p_receive_sites_rev2 makes it):
%     ant_fb_db      the model's front-to-back ratio (dB) from the table, or
%                    the mean fb_db over the table's models (one value per
%                    model) when the model isn't in it (Nick, 2026-12-22:
%                    "Apply the average f/b")
%     ant_fb_source  "table" or "table_mean"
%   The join is on the model alone, trimmed and case-insensitive: the
%   workbook spells one manufacturer several ways, but each model appears
%   under one (PLAN_antenna_backlobe.md, RP-04). The table's
%   workbook_manufacturer is only checked, and a mismatch is reported.
%
%   The table (CSV) needs columns model, workbook_manufacturer,
%   manufacturer, fb_db, band_mhz, source, url, verify_flag, note; every
%   text column is read as text, so a model like 123E4 stays text.
%
%   report: fb_mean_db, n_table, n_mean, unmatched (table: model, n_sites;
%   blank models as "(blank)"), manufacturer_mismatch (table: data_label1,
%   ant_model, ant_manufacturer, table_manufacturer).
%
%   Errors: p2p:FbTable (missing file or column, a repeated model, an
%   fb_db not finite or outside 30 to 80 dB, or a blank model).
%   Built-ins: detectImportOptions/readtable (text types), upper/strtrim,
%   ismember (join), groupsummary (unmatched counts), mean.
%   DRAFT//PRE-DECISIONAL.
arguments
    sites table
    fb_table_file (1, 1) string
end
if ~isfile(fb_table_file)
    error("p2p:FbTable", "F/B table %s not found.", fb_table_file);
end
need = ["model", "workbook_manufacturer", "manufacturer", "fb_db", "band_mhz", "source", "url", "verify_flag", "note"];
io = detectImportOptions(fb_table_file, TextType="string", Delimiter=",");
missing_cols = setdiff(need, string(io.VariableNames));
if ~isempty(missing_cols)
    error("p2p:FbTable", "F/B table %s is missing column(s): %s.", fb_table_file, strjoin(missing_cols, ", "));
end
text_cols = setdiff(need, ["fb_db", "verify_flag"]);
io = setvartype(io, text_cols, "string");
io = setvartype(io, ["fb_db", "verify_flag"], "double");
fb = readtable(fb_table_file, io);
key = upper(strtrim(fb.model));
if any(key == "" | ismissing(key))
    error("p2p:FbTable", "F/B table %s has a blank model.", fb_table_file);
end
[u, ~, g] = unique(key);
if numel(u) < numel(key)
    error("p2p:FbTable", "F/B table %s lists model %s more than once.", fb_table_file, u(find(accumarray(g, 1) > 1, 1)));
end
if any(~isfinite(fb.fb_db) | fb.fb_db < 30 | fb.fb_db > 80)
    error("p2p:FbTable", "F/B table %s has an fb_db outside 30 to 80 dB.", fb_table_file);
end

fb_mean = mean(fb.fb_db);
site_key = upper(strtrim(string(sites.ant_model)));
site_key(ismissing(site_key)) = "";
[hit, loc] = ismember(site_key, key);
hit = hit & site_key ~= "";
% ASSUMPTION: a model that is not in the table gets the mean front-to-back ratio of the table (dB)
sites.ant_fb_db = repmat(fb_mean, height(sites), 1);
sites.ant_fb_db(hit) = fb.fb_db(loc(hit));
sites.ant_fb_source = repmat("table_mean", height(sites), 1);
sites.ant_fb_source(hit) = "table";

shown = site_key;
shown(shown == "") = "(blank)";
um = table(shown(~hit), VariableNames="model");
if isempty(um)
    unmatched = table(strings(0, 1), zeros(0, 1), VariableNames=["model", "n_sites"]);
else
    unmatched = groupsummary(um, "model");
    unmatched.Properties.VariableNames{"GroupCount"} = 'n_sites';
end
site_mf = upper(strtrim(string(sites.ant_manufacturer)));
tab_mf = strings(height(sites), 1);
tab_mf(hit) = upper(strtrim(fb.workbook_manufacturer(loc(hit))));
bad = hit & site_mf ~= tab_mf;
manufacturer_mismatch = table(string(sites.data_label1(bad)), string(sites.ant_model(bad)), ...
    string(sites.ant_manufacturer(bad)), fb.workbook_manufacturer(loc(bad)), ...
    VariableNames=["data_label1", "ant_model", "ant_manufacturer", "table_manufacturer"]);
report = struct(fb_mean_db=fb_mean, n_table=nnz(hit), n_mean=nnz(~hit), unmatched=unmatched, ...
    manufacturer_mismatch=manufacturer_mismatch);
end
