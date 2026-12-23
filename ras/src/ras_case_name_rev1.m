function name = ras_case_name_rev1(q)
%RAS_CASE_NAME_REV1 File name part for one zone case.
%   name = RAS_CASE_NAME_REV1(q) takes one row of the zone cases table
%   (ras_cell_sim_data_rev1) and returns <level>_<mitigation>dB for the
%   workbook's own EIRP, or <level>_<case>_<density>dBmMHz_<mitigation>dB for
%   an imt-matlab case.
%
%   DRAFT//PRE-DECISIONAL.

arguments
    q (1, :) table
end
name = compose("%s_%gdB", q.level_name, q.mitigation_dB);
if q.eirp_case ~= "fixed"
    name = compose("%s_%s_%.10gdBmMHz_%gdB", q.level_name, q.eirp_case, q.eirp_density_dbm_mhz, q.mitigation_dB);
end
end
