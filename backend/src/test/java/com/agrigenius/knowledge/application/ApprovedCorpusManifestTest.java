package com.agrigenius.knowledge.application;

import static org.assertj.core.api.Assertions.assertThat;

import java.nio.file.Path;
import java.util.List;
import java.util.Set;
import org.junit.jupiter.api.Test;

/**
 * Guards the committed corpus in {@code knowledge/}: every file listed in the manifest must exist, match its
 * SHA-256, carry an allowlisted licence (no non-commercial or synthetic data) and use known crop codes.
 * A hand edit to an article without regenerating the manifest fails here, not at ingestion time.
 */
class ApprovedCorpusManifestTest {

    /** Crop codes seeded by V3 (crops table). */
    private static final Set<String> CROPS = Set.of("apple", "banana", "blackgram", "chickpea", "coconut", "coffee", "cotton",
            "grapes", "jute", "kidneybeans", "lentil", "maize", "mango", "mothbeans", "mungbean", "muskmelon", "orange", "papaya",
            "pigeonpeas", "pomegranate", "rice", "watermelon");

    @Test
    void committedManifestIsValidAndMatchesItsFiles() {
        List<ManifestEntry> entries = new KnowledgeManifestLoader(false, false).load(Path.of("..", "knowledge"), CROPS);

        assertThat(entries).hasSizeGreaterThanOrEqualTo(30);
        assertThat(entries).extracting(ManifestEntry::language).contains("en", "te");
        assertThat(entries).allSatisfy(e -> assertThat(e.licence()).isEqualTo("CC-BY-SA-4.0"));
    }
}
