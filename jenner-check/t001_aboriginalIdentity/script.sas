/* jenner-check bundle: WatDurCodeGroup/ribosome
 * Source: src/validate.sas + src/aboriginalIdentity.sas (unmodified macro
 * definitions, copied verbatim from the repo).
 *
 * ribosome's macros are designed to run against the master CCHS
 * (Canadian Community Health Survey) extract, which is not distributed
 * with the repo. The macro body below is byte-identical to the repo's
 * src/aboriginalIdentity.sas; only the driving DATA step at the bottom
 * (a small mock cchs_data table shaped like the survey codebook the
 * macro documents: ont_id, sdcdvabt) is new, so the macro can be
 * exercised standalone.
 */

%macro validate(data=,include=);
%local data include;
/*********************************************************/
/*   Parameter validation                         */
/*********************************************************/
/*parameter validation -- input dataset */
%if %length(&data)=0 %then %do;
   %let _varflag=E;
   %let _varmsg= A dataset name is required for parameter OUT!;
   %goto err_exit;
%end;
%else %do;
   %let _dsid=%sysfunc(exist(&data,data)); /* check that &data exists */
   %if &_dsid=0 %then %do;
      %let _varflag=E;
      %let _varmsg= The dataset &data does not exist!;
      %goto err_exit;
   %end;
%end;

/* parameter validation -- demographic variables */
/*Loop through each demographic variable*/
%if %length(&include) ne 0 %then %do;
  %let _dsid=%sysfunc(open(&data)); /* DATA parameter from macro definition */
  %local count this_var;
  %let count=1;
  %let this_var = %qscan(&include,&count,%str( ));
  %do %while(&this_var ne);
    %let _varnum=%sysfunc(varnum(&_dsid,&this_var));
    %if &_varnum=0 %then %do; /* variable not found -- throw warning */
       %let _varflag=E;
       %let _varmsg= The variable &this_var does not exits in the dataset &data.!;
       %goto err_exit;
    %end;
    %let count = %eval(&count+1);
    %let this_var = %qscan(&demographics,&count,%str( ));
  %end;
%end;
%goto clean_exit;

%err_exit:
   /* Print the errors to the log */
   %put ====================================================;
   %put The following error occurred while running the macro:;
   %put &_varmsg;
   %put;
   %put Please review input and try again.;
   %put;
   %put The macro will stop execution.;
   %put ====================================================;
   /* When an error is encountered, stop execution of program */
   %abort;
%clean_exit:
   %put ====================================================;
   %put No invalid parameters were detected.;
   %put The macro will continue dummy coding.;
   %put ====================================================;

%mend validate;

/* ================================================================
 * Dummy code for aboriginal identity
 *
 * Default output var = aboriginalIdentity
 * ================================================================
 * | Code | Description                                           |
 * | ----------------------------------------                     |
 * | 0    | Aboriginal identity                                   |
 * | 1    | Non-aboriginal identity                               |
 * | .    | Population exclusion or required info is missing      |
 * |==============================================================|
 *
 * Population exclusion:
 * =====================
 * 1. Born outside of Canada, United States, Germany, or Greenland
 *
 * ================================================================
 */
%macro aboriginalIdentity(out=aboriginalIdentity,
                          cchs_data=,
                          demographics=);
%local out cchs_data demographics;
  /*Parameter validation*/
  %validate(data=&cchs_data,include=&demographics)
  data &out;
    set &cchs_data.(keep=ont_id sdcdvabt &demographics);
    select(sdcdvabt);
      when(1) aboriginalIdentity = 0;
      when(2) aboriginalIdentity = 1;
      otherwise aboriginalIdentity = .;
    end;
  run;
%mend aboriginalIdentity;

/* --- mock cchs_data (synthetic, shaped like the CCHS codebook the
   macro documents; sdcdvabt: 1=Aboriginal identity, 2=Non-aboriginal,
   96/97/99=not stated) --- */
data work.mock_cchs;
  length ont_id 8 sdcdvabt 8;
  input ont_id sdcdvabt;
  datalines;
1001 1
1002 2
1003 2
1004 1
1005 96
1006 2
1007 1
1008 2
1009 99
1010 2
;
run;

%aboriginalIdentity(out=work.aboriginal_out, cchs_data=work.mock_cchs)

proc print data=work.aboriginal_out noobs;
  title "aboriginalIdentity output (mock CCHS sample)";
run;

proc freq data=work.aboriginal_out;
  tables aboriginalIdentity / missing;
  title "aboriginalIdentity frequency";
run;
