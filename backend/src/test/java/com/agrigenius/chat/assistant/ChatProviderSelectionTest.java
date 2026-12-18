package com.agrigenius.chat.assistant;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.springframework.ai.model.openai.autoconfigure.OpenAiAudioSpeechAutoConfiguration;
import org.springframework.ai.model.openai.autoconfigure.OpenAiAudioTranscriptionAutoConfiguration;
import org.springframework.ai.model.openai.autoconfigure.OpenAiChatAutoConfiguration;
import org.springframework.ai.model.openai.autoconfigure.OpenAiEmbeddingAutoConfiguration;
import org.springframework.ai.model.openai.autoconfigure.OpenAiImageAutoConfiguration;
import org.springframework.ai.model.openai.autoconfigure.OpenAiModerationAutoConfiguration;
import org.springframework.ai.model.tool.autoconfigure.ToolCallingAutoConfiguration;
import org.springframework.ai.openai.OpenAiChatModel;
import org.springframework.boot.autoconfigure.AutoConfigurations;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;

/**
 * Which OpenAI models start for each CHAT_PROVIDER value. Only chat may ever start: the starter would
 * otherwise also switch on image, audio, moderation and embedding models and demand a key at startup.
 * No request is sent to OpenAI here.
 */
class ChatProviderSelectionTest {

    /** The switches application.yml sets for every environment. */
    private static final String[] APP_DEFAULTS = {
            "spring.ai.model.embedding=none",
            "spring.ai.model.image=none",
            "spring.ai.model.audio.speech=none",
            "spring.ai.model.audio.transcription=none",
            "spring.ai.model.moderation=none"
    };

    private final ApplicationContextRunner runner = new ApplicationContextRunner()
            .withConfiguration(AutoConfigurations.of(ToolCallingAutoConfiguration.class,
                    OpenAiChatAutoConfiguration.class, OpenAiEmbeddingAutoConfiguration.class,
                    OpenAiImageAutoConfiguration.class, OpenAiAudioSpeechAutoConfiguration.class,
                    OpenAiAudioTranscriptionAutoConfiguration.class, OpenAiModerationAutoConfiguration.class))
            .withPropertyValues(APP_DEFAULTS);

    @Test
    void openAiProviderStartsOnlyTheChatModel() {
        runner.withPropertyValues("spring.ai.model.chat=openai", "spring.ai.openai.api-key=test-key-not-real")
                .run(context -> {
                    assertThat(context).hasNotFailed();
                    assertThat(context).hasSingleBean(OpenAiChatModel.class);
                    assertThat(context.getBeanNamesForType(Object.class))
                            .noneMatch(name -> name.matches("(?i)openAi(Image|AudioSpeech|AudioTranscription|Moderation|Embedding)Model"));
                });
    }

    @Test
    void openAiCompatibleProviderSuchAsGeminiStartsWithItsOwnBaseUrl() {
        runner.withPropertyValues("spring.ai.model.chat=openai", "spring.ai.openai.api-key=test-key-not-real",
                        "spring.ai.openai.base-url=https://generativelanguage.googleapis.com/v1beta/openai",
                        "spring.ai.openai.chat.options.model=gemini-3.5-flash-lite")
                .run(context -> {
                    assertThat(context).hasNotFailed();
                    assertThat(context).hasSingleBean(OpenAiChatModel.class);
                });
    }

    @Test
    void noneProviderStartsNoOpenAiModelAndNeedsNoKey() {
        runner.withPropertyValues("spring.ai.model.chat=none")
                .run(context -> {
                    assertThat(context).hasNotFailed();
                    assertThat(context).doesNotHaveBean(OpenAiChatModel.class);
                });
    }
}
