function cell_sim_data = select_cell_sim_data_rev1(app, cell_sim_data, data_label1)
%SELECT_CELL_SIM_DATA_REV1 Keep only the chosen locations (data_label1) of cell_sim_data.
%   cell_sim_data = SELECT_CELL_SIM_DATA_REV1(app, cell_sim_data, data_label1)
%   returns the header row plus the rows whose data_label1 is in
%   data_label1, in cell_sim_data's order. Use it to run the wrapper on one
%   site, or a few, out of every site in the workbook.
%
%   Inputs
%     cell_sim_data  header row plus one row per location
%     data_label1    labels to keep (string array), for example "LINK_A"
%
%   Errors: p2p:Select (no data_label1 column, a repeated label, or a
%   requested label that isn't a location; the message lists them).
%
%   Built-ins: matches, ismember, setdiff.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    cell_sim_data cell
    data_label1 string {mustBeNonempty}
end

col = find(matches(string(cell_sim_data(1, :)), "data_label1"));
if numel(col) ~= 1
    error("p2p:Select", "cell_sim_data needs exactly one data_label1 column.");
end
labels = string(cell_sim_data(2:end, col));
if numel(unique(labels)) ~= numel(labels)
    error("p2p:Select", "cell_sim_data has repeated data_label1 values.");
end
unknown = setdiff(data_label1, labels);
if ~isempty(unknown)
    error("p2p:Select", "Not a location in cell_sim_data: %s.", strjoin(unknown, ", "));
end
keep = ismember(labels, data_label1);
cell_sim_data = cell_sim_data([true; keep], :);
end
