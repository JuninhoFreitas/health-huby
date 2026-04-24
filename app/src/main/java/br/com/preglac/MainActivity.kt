package br.com.preglac

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ExposedDropdownMenuBox
import androidx.compose.material3.ExposedDropdownMenuDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.MenuAnchorType
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import br.com.preglac.data.MedicationCatalog
import br.com.preglac.data.MedicationRepository
import br.com.preglac.ui.theme.PregLacTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            PregLacTheme {
                Surface(
                    modifier = Modifier.fillMaxSize(),
                    color = MaterialTheme.colorScheme.background
                ) {
                    PregLacApp(repository = remember { MedicationRepository(applicationContext) })
                }
            }
        }
    }
}

private sealed interface MedicationUiState {
    data object Loading : MedicationUiState
    data class Success(val catalog: MedicationCatalog) : MedicationUiState
    data class Error(val message: String) : MedicationUiState
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PregLacApp(repository: MedicationRepository) {
    val uiState by produceState<MedicationUiState>(
        initialValue = MedicationUiState.Loading,
        key1 = repository
    ) {
        value = runCatching {
            val catalog = repository.loadCatalog()
            if (catalog.medications.isEmpty()) {
                MedicationUiState.Error("The catalog did not return any medications.")
            } else {
                MedicationUiState.Success(catalog)
            }
        }.getOrElse {
            MedicationUiState.Error("The medication catalog could not be loaded.")
        }
    }

    Box(modifier = Modifier.fillMaxSize()) {
        BackgroundIllustrations()

        Scaffold(
            containerColor = Color.Transparent,
            topBar = {
                TopAppBar(
                    title = { Text(text = stringResource(id = R.string.app_name)) },
                    colors = TopAppBarDefaults.topAppBarColors(
                        containerColor = Color.Transparent
                    )
                )
            }
        ) { innerPadding ->
            when (val state = uiState) {
                MedicationUiState.Loading -> {
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .padding(innerPadding),
                        contentAlignment = Alignment.Center
                    ) {
                        CircularProgressIndicator()
                    }
                }

                is MedicationUiState.Error -> {
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .padding(innerPadding)
                            .padding(24.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            text = state.message,
                            style = MaterialTheme.typography.bodyLarge
                        )
                    }
                }

                is MedicationUiState.Success -> {
                    MedicationLookupScreen(
                        catalog = state.catalog,
                        modifier = Modifier.padding(innerPadding)
                    )
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun MedicationLookupScreen(
    catalog: MedicationCatalog,
    modifier: Modifier = Modifier
) {
    val scrollState = rememberScrollState()
    val medicationsById = remember(catalog.medications) {
        catalog.medications.associateBy { it.id }
    }

    var medicationQuery by rememberSaveable { mutableStateOf("") }
    var selectedMedicationId by rememberSaveable { mutableStateOf<Int?>(null) }
    var medicationMenuExpanded by remember { mutableStateOf(false) }

    val currentMedication = selectedMedicationId?.let { medicationsById[it] }
    val normalizedQuery = remember(medicationQuery) {
        MedicationRepository.normalizeForSearch(medicationQuery)
    }
    val filteredMedications = remember(catalog.medications, normalizedQuery) {
        catalog.medications.filter { it.matchesQuery(normalizedQuery) }
            .take(if (normalizedQuery.isBlank()) 30 else 40)
    }

    LaunchedEffect(catalog.medications) {
        if (selectedMedicationId != null && currentMedication == null) {
            selectedMedicationId = null
            medicationQuery = ""
        }
    }

    LaunchedEffect(currentMedication?.id, currentMedication?.displayName) {
        if (currentMedication != null) {
            medicationQuery = currentMedication.displayName
        }
    }

    fun selectMedication(medicationId: Int, displayName: String) {
        selectedMedicationId = medicationId
        medicationQuery = displayName
        medicationMenuExpanded = false
    }

    Column(
        modifier = modifier
            .fillMaxSize()
            .verticalScroll(scrollState)
            .padding(horizontal = 20.dp, vertical = 16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        Card(
            colors = CardDefaults.cardColors(
                containerColor = MaterialTheme.colorScheme.surface.copy(alpha = 0.92f)
            ),
            elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)
        ) {
            Column(
                modifier = Modifier.padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Text(
                    text = "Available medications: ${catalog.medications.size}",
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.SemiBold
                )

                ExposedDropdownMenuBox(
                    expanded = medicationMenuExpanded && filteredMedications.isNotEmpty(),
                    onExpandedChange = {
                        medicationMenuExpanded = !medicationMenuExpanded
                    }
                ) {
                    OutlinedTextField(
                        value = medicationQuery,
                        onValueChange = { newValue ->
                            medicationQuery = newValue
                            medicationMenuExpanded = true
                            if (currentMedication?.displayName != newValue) {
                                selectedMedicationId = null
                            }
                        },
                        modifier = Modifier
                            .fillMaxWidth()
                            .menuAnchor(MenuAnchorType.PrimaryEditable),
                        label = { Text("Search medication") },
                        placeholder = { Text("Type a medication name") },
                        singleLine = true,
                        trailingIcon = {
                            ExposedDropdownMenuDefaults.TrailingIcon(expanded = medicationMenuExpanded)
                        },
                        keyboardOptions = KeyboardOptions(
                            capitalization = KeyboardCapitalization.Words
                        )
                    )

                    ExposedDropdownMenu(
                        expanded = medicationMenuExpanded && filteredMedications.isNotEmpty(),
                        onDismissRequest = { medicationMenuExpanded = false }
                    ) {
                        filteredMedications.forEach { medication ->
                            DropdownMenuItem(
                                text = {
                                    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                        Text(
                                            text = medication.name,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                            fontWeight = FontWeight.Medium
                                        )
                                        medication.disambiguationText?.let { subtitle ->
                                            Text(
                                                text = subtitle,
                                                style = MaterialTheme.typography.bodySmall,
                                                color = MaterialTheme.colorScheme.onSurfaceVariant
                                            )
                                        }
                                    }
                                },
                                onClick = { selectMedication(medication.id, medication.displayName) }
                            )
                        }
                    }
                }

                if (medicationQuery.isNotBlank()) {
                    Text(
                        text = if (filteredMedications.isEmpty()) {
                            "No medications found."
                        } else {
                            "Results shown: ${filteredMedications.size}."
                        },
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
        }

        if (currentMedication != null) {
            Card(
                colors = CardDefaults.cardColors(
                    containerColor = MaterialTheme.colorScheme.surface.copy(alpha = 0.94f)
                ),
                elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)
            ) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(16.dp)
                ) {
                    Text(
                        text = currentMedication.name,
                        style = MaterialTheme.typography.headlineSmall,
                        fontWeight = FontWeight.Bold
                    )

                    currentMedication.disambiguationText?.let { disambiguationText ->
                        Text(
                            text = disambiguationText,
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }

                    DetailCard(
                        title = "Summary",
                        content = currentMedication.summary.ifBlank {
                            "No summary is available for this medication."
                        }
                    )
                }
            }
        } else {
            Card(
                colors = CardDefaults.cardColors(
                    containerColor = MaterialTheme.colorScheme.surface.copy(alpha = 0.9f)
                )
            ) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Text(
                        text = "How to use",
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.SemiBold
                    )
                    Text(
                        text = "1. Search for a medication by name.",
                        style = MaterialTheme.typography.bodyMedium
                    )
                    Text(
                        text = "2. Select a result to open its English summary.",
                        style = MaterialTheme.typography.bodyMedium
                    )
                    Text(
                        text = "3. This Lite version shows only the Summary section.",
                        style = MaterialTheme.typography.bodyMedium
                    )
                }
            }
        }

        FooterCard()
    }
}

@Composable
private fun BackgroundIllustrations() {
    Box(modifier = Modifier.fillMaxSize()) {
        Image(
            painter = painterResource(id = R.drawable.top_background),
            contentDescription = null,
            modifier = Modifier
                .align(Alignment.TopCenter)
                .fillMaxWidth(),
            contentScale = ContentScale.FillWidth,
            alpha = 0.98f
        )
        Image(
            painter = painterResource(id = R.drawable.bottom_background),
            contentDescription = null,
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .fillMaxWidth(),
            contentScale = ContentScale.FillWidth,
            alpha = 0.98f
        )
    }
}

@Composable
private fun FooterCard() {
    Card(
        colors = CardDefaults.cardColors(
            containerColor = MaterialTheme.colorScheme.surface.copy(alpha = 0.9f)
        )
    ) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text(
                text = "Important notice",
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.SemiBold
            )
            SelectionContainer {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text(
                        text = "This application is an informational support tool only. Clinical assessment, professional judgment, and the final prescription must always be performed and validated by the responsible healthcare professional.",
                        style = MaterialTheme.typography.bodyMedium
                    )
                    Text(
                        text = "Source: WEINER, Carl P.; MASON, Clifford. Drugs for Pregnant and Lactating Women. 3rd ed. Philadelphia: Elsevier, 2018.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    Text(
                        text = "Aplicativo desenvolvido por Paulo Pellin com aux\u00EDlio de IA.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
        }
    }
}

@Composable
private fun DetailCard(
    title: String,
    content: String
) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(
            text = title,
            style = MaterialTheme.typography.titleMedium,
            fontWeight = FontWeight.SemiBold
        )
        SelectionContainer {
            Text(
                text = content,
                style = MaterialTheme.typography.bodyMedium
            )
        }
    }
}
