/* jenner-check bundle: WatDurCodeGroup/ribosome
 * Source: src/mergeBootWt.sas (unmodified macro definition, copied
 * verbatim from the repo).
 *
 * mergeBootWt is the one ribosome macro that isn't a per-indicator
 * recode: it PROC SORTs and MERGEs a dummy-coded analysis dataset
 * with the CCHS bootstrap-weights file by ont_id, conditionally
 * carrying a population-exclusion weight (excwgt) when the analysis
 * data has an EXCLUDE flag -- exercising PROC SORT + MERGE rather
 * than the SELECT-recode pattern the other bundles cover. It doesn't
 * call %validate. The driving DATA steps at the bottom are new (a
 * small mock analysis_data with an EXCLUDE flag, matching the shape
 * mergeBootWt's own %sysfunc(varnum(...,EXCLUDE)) check looks for,
 * plus a mock boot_data with a sample weight); the macro body above
 * is the repo's, byte-for-byte.
 */

%macro mergeBootWt(out=,analysis_data=,boot_data=);
  /* Check whether we have population exclusions */
  %local rc ds hasExclude bs_msg wt_msg analysis_data boot_data out;
  %let ds = %sysfunc(open(&analysis_data));
  %let hasExclude = %sysfunc(varnum(&ds,EXCLUDE));
  %let rc = %sysfunc(close(&ds));
  %if &hasExclude ne 0 %then %do;
    %let bs_msg = A population exclusion was applied to the sample weight.;
    %let wgt_msg = Use the variable excwgt in all PROC steps related to this population.;
  %end;
  %else %do;
    %let bs_msg = No population exclusions were applied.;
    %let wgt_msg = Use the variable fwgt in all PROC steps. No addtional weight variables were created.;
  %end;

  /* Sort as a precaution */
  proc sort data=&analysis_data;
    by ont_id;
  run;
  proc sort data=&boot_data;
    by ont_id;
  run;
  /* MERGE THEM ALL!! */
  data &out;
    merge &analysis_data &boot_data;
    by ont_id;
  %if &hasExclude %then %do;
    if exclude then excwgt = .;
    else excwgt = fwgt;
  %end;
  run;
  %put ===============================;
  %put &bs_msg;
  %put &wgt_msg;
  %put ===============================;
%mend mergeBootWt;
/* --- mock analysis_data: output of an upstream dummy-coding macro,
   deliberately unsorted by ont_id (mergeBootWt PROC SORTs internally),
   with an EXCLUDE flag so the hasExclude branch fires --- */
data work.mock_analysis;
  length ont_id 8 aboriginalIdentity 8 exclude 8;
  input ont_id aboriginalIdentity exclude;
  datalines;
1003 1 .
1001 0 .
1004 . 1
1002 1 .
;
run;

/* --- mock boot_data: the CCHS bootstrap sample-weights file, keyed
   on ont_id, also unsorted --- */
data work.mock_boot;
  length ont_id 8 fwgt 8;
  input ont_id fwgt;
  datalines;
1002 184.3
1004 201.7
1001 176.9
1003 195.4
;
run;

%mergeBootWt(out=work.merged_out, analysis_data=work.mock_analysis, boot_data=work.mock_boot)

proc print data=work.merged_out noobs;
  var ont_id aboriginalIdentity exclude fwgt excwgt;
  title "mergeBootWt output (mock analysis + bootstrap weight data)";
run;
