function cell_sim_data = drop_mitigation_column_rev1(app, cell_sim_data)
%DROP_MITIGATION_COLUMN_REV1 cell_sim_data without array_mitigation, as Parts 0 to 2 use it.
%   cell_sim_data = DROP_MITIGATION_COLUMN_REV1(app, cell_sim_data) removes
%   the column array_mitigation, when there is one. Only Parts 3 and 4 read
%   it. Parts 0 to 2 compare a site's whole row with the row they used
%   before, so without this a changed list would compute path loss again.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    app %#ok<INUSA> app keeps the shared call signature
    cell_sim_data cell
end
if ~isempty(cell_sim_data)
    cell_sim_data(:, string(cell_sim_data(1, :)) == "array_mitigation") = [];
end
end
