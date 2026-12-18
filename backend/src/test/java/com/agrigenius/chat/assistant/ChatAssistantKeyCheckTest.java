package com.agrigenius.chat.assistant;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;

import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.openai.OpenAiChatModel;
import org.springframework.mock.env.MockEnvironment;

/** CHAT_PROVIDER=openai without OPENAI_API_KEY must leave chat disabled (503 CHAT_DISABLED), not broken. */
class ChatAssistantKeyCheckTest {

    private final ChatModel openAi = mock(OpenAiChatModel.class);

    @Test
    void openAiWithoutKeyIsNotConfigured() {
        assertThat(ChatAssistantConfig.hasProviderKey(openAi, new MockEnvironment())).isFalse();
        assertThat(ChatAssistantConfig.hasProviderKey(openAi,
                new MockEnvironment().withProperty("spring.ai.openai.api-key", "  "))).isFalse();
    }

    @Test
    void openAiWithKeyIsConfigured() {
        assertThat(ChatAssistantConfig.hasProviderKey(openAi,
                new MockEnvironment().withProperty("spring.ai.openai.api-key", "test-key-not-real"))).isTrue();
        assertThat(ChatAssistantConfig.hasProviderKey(openAi,
                new MockEnvironment().withProperty("spring.ai.openai.chat.api-key", "test-key-not-real"))).isTrue();
    }

    @Test
    void otherModelsNeedNoKey() {
        assertThat(ChatAssistantConfig.hasProviderKey(new ScriptedChatModel(), new MockEnvironment())).isTrue();
    }
}
