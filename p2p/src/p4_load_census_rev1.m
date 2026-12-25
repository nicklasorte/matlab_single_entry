function c = p4_load_census_rev1()
%P4_LOAD_CENSUS_REV1 The three census_2020_dataset tiger2023 files, found on the path (setup_p2p_rev1).
%   c = P4_LOAD_CENSUS_REV1() returns a struct with tracts, ua, and pea.
%   Errors: p2p:Part4Inputs.
%
%   DRAFT//PRE-DECISIONAL.

names = ["Cascade_new_full_census_2023_UA.mat", "cell_urbanarea_census_data_2020_2023.mat", "cell_pea_census_data_2020_2023.mat"];
vars = ["new_full_census_2020", "cell_ua_census_data_2020", "cell_pea_census_data_2020"];
v = cell(1, 3);
for k = 1:3
    f = string(which(names(k)));
    if f == ""
        error("p2p:Part4Inputs", "Can't find %s (census_2020_dataset tiger2023; run setup_p2p_rev1).", names(k));
    end
    v{k} = load(f, vars(k)).(vars(k));
end
c = struct(tracts=v{1}, ua=v(2), pea=v(3));                   % v(2) is a 1-by-1 cell, so the field keeps the cell array
end
