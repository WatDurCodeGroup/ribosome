/* jenner-check bundle: WatDurCodeGroup/ribosome
 * Source: src/validate.sas + src/adultBMI.sas (unmodified macro
 * definitions, copied verbatim from the repo).
 *
 * adultBMI exercises the excBreastfeeding=TRUE/FALSE macro-parameter
 * branch (a %if/%else on %upcase(&excBreastfeeding)) that applies a
 * population exclusion and sets an EXCLUDE flag -- a different code
 * path than the plain recode macros. The driving DATA step is new
 * (mock cchs_data shaped like hwtdvisw/mex_110 from the macro's own
 * header comment), everything above it is the repo's macro body.
 */

%macro validate(data=,include=);
%local data include;
%if %length(&data)=0 %then %do;
   %let _varflag=E;
   %let _varmsg= A dataset name is required for parameter OUT!;
   %goto err_exit;
%end;
%else %do;
   %let _dsid=%sysfunc(exist(&data,data));
   %if &_dsid=0 %then %do;
      %let _varflag=E;
      %let _varmsg= The dataset &data does not exist!;
      %goto err_exit;
   %end;
%end;
%if %length(&include) ne 0 %then %do;
  %let _dsid=%sysfunc(open(&data));
  %local count this_var;
  %let count=1;
  %let this_var = %qscan(&include,&count,%str( ));
  %do %while(&this_var ne);
    %let _varnum=%sysfunc(varnum(&_dsid,&this_var));
    %if &_varnum=0 %then %do;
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
   %put ====================================================;
   %put The following error occurred while running the macro:;
   %put &_varmsg;
   %put;
   %put Please review input and try again.;
   %put;
   %put The macro will stop execution.;
   %put ====================================================;
   %abort;
%clean_exit:
   %put ====================================================;
   %put No invalid parameters were detected.;
   %put The macro will continue dummy coding.;
   %put ====================================================;

%mend validate;

/* ===========================================================
 * Dummy code for adult BMI
 *
 * Default output var = adultBMI
 * ===========================================================
 * | Code | Description                                      |
 * | ------------------------------------------------------- |
 * | 1    | Underweight                                      |
 * | 2    | Normal weight                                    |
 * | 3    | Overweight or Obese (class I, II, or III)        |
 * | .    | Population exclusions or required info is missing|
 * |=========================================================|
 *
 * Population exclusions
 * =====================
 * 1. Breastfeeding women
 *
 * ===========================================================
 */
%macro adultBMI(out=adultBMI,
                cchs_data=,
                demographics=,
				excBreastfeeding=true);
%local out cchs_data demographics excBreastfeeding;
  /*Parameter validation*/
  %validate(data=&cchs_data,include=&demographics)
  data &out;
    set &cchs_data.(keep=ont_id hwtdvisw mex_110 &demographics);
    select(hwtdvisw);
      when(1) adultBMI = 1;
      when(2) adultBMI = 2;
	  when(3,4,5,6) adultBMI = 3;
      otherwise adultBMI = .;
    end;
	/*Population exclusions*/
%if %upcase(&excBreastfeeding) = TRUE %then %do;
	if mex_110 = 1 then do;
	  adultBMI = .;
	  exclude = 1;
	end;
%end;
%else %if %upcase(&excBreastfeeding) = FALSE %then %do;
  %put ========================================;
  %put population exclusion was not applied;
  %put ========================================;
%end;
%else %do;
  %put ========================================;
  %put The following error occured:;
  %put Valid options for excBreastfeeding are TRUE or FALSE.;
  %put Please review and try again.;
  %put ========================================;
  %abort;
%end;
  run;
%mend adultBMI;

/* --- mock cchs_data (synthetic, shaped like the codebook the macro
   documents: hwtdvisw 1=underweight..6=obese III, mex_110 1=currently
   breastfeeding/2=not) --- */
data work.mock_cchs;
  length ont_id 8 hwtdvisw 8 mex_110 8;
  input ont_id hwtdvisw mex_110;
  datalines;
2001 1 2
2002 2 2
2003 3 2
2004 4 1
2005 5 2
2006 6 1
2007 2 2
2008 9 2
2009 1 1
2010 3 2
;
run;

%adultBMI(out=work.bmi_excluded, cchs_data=work.mock_cchs, excBreastfeeding=TRUE)

proc print data=work.bmi_excluded noobs;
  title "adultBMI output, excBreastfeeding=TRUE (mock CCHS sample)";
run;

proc freq data=work.bmi_excluded;
  tables adultBMI*exclude / missing;
  title "adultBMI x exclude cross-tab";
run;
