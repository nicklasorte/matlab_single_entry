function o = p6_run_options_rev1(rev_folders)
%P6_RUN_OPTIONS_REV1 The transmit and receiver options that made a run's FDR.
%   o = P6_RUN_OPTIONS_REV1(rev_folders)
%   cell_sim_data holds each receiver's FDR but not the base station mask or the
%   receiver selectivity behind it. This starts from p2p_cell_sim_data_rev1's
%   defaults and applies the options that the runner saved in run_inputs.mat, if the
%   folder has one. p6_channel_offsets_rev1 then checks the result against the
%   run's own FDR, so a wrong option stops the run.
%   Fields: tx_bw_mhz, tx_center_mhz, cond_pwr_dbm, oobe_seg, tx_eirp_dbm_mhz,
%   rx_if_norm, rx_loss_db, tx_slope_db_dec, rx_slope_db_dec, freq_rule.
%
%   Errors: p2p:Part6Inputs (two folders were made with different options, or the
%   run set one FDR for every receiver).
%
%   DRAFT//PRE-DECISIONAL.

arguments
    rev_folders (:, 1) string {mustBeFolder, mustBeNonempty}
end
% SOURCE: the defaults of p2p_cell_sim_data_rev1, which these must match. run_inputs.mat replaces
% any that the run changed
base = struct(tx_bw_mhz=275, tx_center_mhz=7262.5, cond_pwr_dbm=37.5 + 10*log10(275/100), ...
    oobe_seg=[7400 7420 -13; 7420 7440 -30; 7430 Inf -40], tx_eirp_dbm_mhz=42.5, ...
    rx_if_norm=[210 180 150 120 90 60 30 18 15.1 15 0]/30, rx_loss_db=[310 270 230 190 150 110 70 30 15 0.1 0], ...
    tx_slope_db_dec=-60, rx_slope_db_dec=-80, freq_rule="lowest_fdr");
for f = 1:numel(rev_folders)                                  % a few folders
    this = base;
    file = fullfile(rev_folders(f), "run_inputs.mat");
    if isfile(file)
        used = load(file, "run_inputs").run_inputs.cell_sim_data;
        if isfield(used, "fdr_dB") && ~isempty(used.fdr_dB)
            error("p2p:Part6Inputs", "%s set one FDR for every receiver (fdr_dB), so it has no channel offsets.", rev_folders(f));
        end
        for name = intersect(string(fieldnames(used)), string(fieldnames(base))).'
            this.(name) = used.(name);
        end
    end
    if f > 1 && ~isequal(this, o)
        error("p2p:Part6Inputs", "The Rev folders were made with different transmit or receiver options.");
    end
    o = this;
end
end
