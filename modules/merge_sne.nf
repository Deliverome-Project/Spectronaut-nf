// merge_sne.nf

process MERGE_SNE {
	
	label 'SN_nf_combine_sne'
	
	input:
	val SPEC_BIN               // First input: path to Spectronaut binary
	val LICENSE                // Second input: license key
	path sne_files
	val PROP_DIA
	val REPORT
	val COND_SETUP

	script:
	"""
        set -euxo pipefail

        echo "Nextflow working directory: \$PWD"
        echo "Input SNE files: ${sne_files}"

        mkdir -p sne_staging

        echo "Checking input SNE files:"
        ls -lh ${sne_files}

        echo "Copying SNE files to DIA output directory..."

        cp -v ${sne_files} sne_staging/

	# Run-count checks (bin/check_run_count.sh): stop (or warn, RUN_COUNT_ACTION) on a mismatch when EXPECTED_RUNS is set.
	# The per-run DIA results are staged as sne_staging/<time>_<run>.sne. A run with two .sne files (e.g. a DIA task that wrote output and was retried) would be merged
	# twice, so count .sne files and distinct runs separately.
	per_run=\$(find sne_staging -maxdepth 1 -name '*.sne')
	check_run_count.sh "MERGE_SNE input: per-run .sne files" \$(printf '%s\n' "\$per_run" | grep -c .) "${params.EXPECTED_RUNS ?: ''}" "${params.RUN_COUNT_ACTION}"
	check_run_count.sh "MERGE_SNE input: distinct runs with a .sne" \$(printf '%s\n' "\$per_run" | grep . | xargs -r -n1 basename | sed -E 's/^[0-9]{8}_[0-9]{6}_//' | sort -u | wc -l) "${params.EXPECTED_RUNS ?: ''}" "${params.RUN_COUNT_ACTION}"
	if [ -n "${COND_SETUP}" ]; then check_run_count.sh "MERGE_SNE input: condition setup rows" \$(tail -n +2 "${COND_SETUP}" | grep -c .) "${params.EXPECTED_RUNS ?: ''}" "${params.RUN_COUNT_ACTION}"; fi

	dotnet ${SPEC_BIN} activate ${LICENSE}

	dotnet ${SPEC_BIN} manageSNE --merge -setTemp ${params.tmp_dir} \
	-d sne_staging \
	-o ${params.dia_output} \
	-n ${params.JOB_NAME} \
	${params.PROP_SEARCH ?: ''}\
	${COND_SETUP ? "-con ${COND_SETUP}" : ""}\
	${REPORT ? "-rs ${REPORT}" : ""}\
	${PROP_DIA ? "-s ${PROP_DIA}" : ""}

	# The merged experiment lists one row per run in <time>_<JOB_NAME>/<JOB_NAME>_RunIdentifications.tsv
	out=\$(ls -td ${params.dia_output}/*_${params.JOB_NAME}/ | head -1)
	check_run_count.sh "MERGE_SNE used (runs in RunIdentifications)" \$(tail -n +2 "\$out/${params.JOB_NAME}_RunIdentifications.tsv" | grep -c .) "${params.EXPECTED_RUNS ?: ''}" "${params.RUN_COUNT_ACTION}"
	"""
}
