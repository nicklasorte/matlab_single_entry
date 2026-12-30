function check_option_names_rev1(app, header)
%CHECK_OPTION_NAMES_REV1 Stop on a column name that is almost an optional column's name.
%   CHECK_OPTION_NAMES_REV1(app, header) stops when a cell_sim_data column
%   matches one of the optional names below but for letter case, spaces,
%   underscores, or other punctuation, such as rx_loss_db or Limit_Rule. An
%   unknown column is ignored, so without this check the setting would do
%   nothing, and the zone would be wrong with no message. A name with another
%   spelling, such as rx_los_dB, can't be told from a column of your own.
%
%   Error: single_entry:OptionName. Built-ins: lower, regexprep, ismember.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    header (1, :) string
end
names = ["sector_start_deg", "sector_width_deg", "limit_rule", "rx_loss_dB", "land_rule", "land_min_elev_m"];
plain = @(s) regexprep(lower(s), "[^a-z0-9]", "");
[close, which_one] = ismember(plain(header), plain(names));
wrong = close & ~ismember(header, names);
if any(wrong)
    k = find(wrong, 1);
    error("single_entry:OptionName", "cell_sim_data has a column %s, which would do nothing. Did you mean %s?", header(k), names(which_one(k)));
end
end
